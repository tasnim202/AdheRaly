import 'package:sqflite/sqflite.dart';

import '../../domain/models/medicine_catalog_item.dart';
import '../../domain/models/treatment_plan.dart';
import '../../domain/models/treatment_summary.dart';
import '../../domain/services/daily_reminder_limit.dart';
import '../catalog/search_normalizer.dart';
import '../database/app_database.dart';
import '../images/medicine_image_storage.dart';

class TreatmentRepository {
  TreatmentRepository({
    AppDatabase? appDatabase,
    MedicineImageStorage? imageStorage,
  })  : _appDatabase = appDatabase ?? AppDatabase.instance,
        _imageStorage = imageStorage ?? MedicineImageStorage();

  static const int maximumActiveDailyTimes = 12;
  final AppDatabase _appDatabase;
  final MedicineImageStorage _imageStorage;

  Future<int> create(TreatmentPlanDraft draft) async {
    final Database db = await _appDatabase.database;
    return db.transaction((Transaction txn) async {
      await _ensureDailyTimeLimit(
        txn,
        requestedStartDate: draft.startDateSql,
        requestedEndDate: draft.endDateSql,
        requestedCount: draft.reminderMinutes.length,
      );
      final int now = DateTime.now().toUtc().millisecondsSinceEpoch;
      final int planId = await txn.insert('treatment_plans', <String, Object?>{
        'medicine_id': draft.medicineId,
        'medicine_strength_id': draft.medicineStrengthId,
        'start_date': draft.startDateSql,
        'end_date': draft.endDateSql,
        'status': 'active',
        'created_at_utc_ms': now,
        'updated_at_utc_ms': now,
      });
      await _reactivateTimes(txn, planId, draft.reminderMinutes, now);
      return planId;
    });
  }

  Future<void> update(
    int planId,
    TreatmentPlanDraft draft, {
    String? manualDose,
  }) async {
    final Database db = await _appDatabase.database;
    await db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> existingRows = await txn.rawQuery(
        '''
        SELECT
          tp.medicine_id,
          m.entry_type,
          m.scientific_name_ar,
          m.scientific_name_en,
          m.trade_name_ar,
          m.trade_name_en
        FROM treatment_plans tp
        JOIN medicines m ON m.medicine_id = tp.medicine_id
        WHERE tp.treatment_plan_id = ?
        LIMIT 1
        ''',
        <Object?>[planId],
      );
      if (existingRows.isEmpty) {
        throw StateError('Treatment plan $planId was not found.');
      }
      final Map<String, Object?> existing = existingRows.single;
      if (existing['medicine_id'] != draft.medicineId) {
        throw ArgumentError(
          'Changing the medicine on an existing plan is not supported. '
          'Create a new plan instead.',
        );
      }
      final bool isUserMedicine = existing['entry_type'] == 'user';
      if (isUserMedicine) {
        final String dose = manualDose?.trim() ?? '';
        if (dose.isEmpty) {
          throw ArgumentError('A manually added medicine requires a dose.');
        }
        final String searchAr = normalizeArabicSearch(
          '${existing['scientific_name_ar']} '
          '${existing['trade_name_ar']} $dose',
        );
        final String searchEn = normalizeEnglishSearch(
          '${existing['scientific_name_en']} '
          '${existing['trade_name_en']} $dose',
        );
        await txn.update(
          'medicines',
          <String, Object?>{
            'strength': dose,
            'search_name_ar': searchAr,
            'search_name_en': searchEn,
            'updated_at_utc_ms': DateTime.now().toUtc().millisecondsSinceEpoch,
          },
          where: 'medicine_id = ?',
          whereArgs: <Object?>[draft.medicineId],
        );
      } else if (draft.medicineStrengthId == null) {
        throw ArgumentError('A catalog medicine requires a strength.');
      }
      await _ensureDailyTimeLimit(
        txn,
        requestedStartDate: draft.startDateSql,
        requestedEndDate: draft.endDateSql,
        requestedCount: draft.reminderMinutes.length,
        excludingPlanId: planId,
      );
      final int now = DateTime.now().toUtc().millisecondsSinceEpoch;
      final int changed = await txn.update(
        'treatment_plans',
        <String, Object?>{
          'start_date': draft.startDateSql,
          'end_date': draft.endDateSql,
          'medicine_strength_id': draft.medicineStrengthId,
          'status': 'active',
          'updated_at_utc_ms': now,
        },
        where: 'treatment_plan_id = ?',
        whereArgs: <Object?>[planId],
      );
      if (changed != 1) {
        throw StateError('Treatment plan $planId was not found.');
      }
      await txn.update(
        'reminder_times',
        <String, Object?>{'is_active': 0},
        where: 'treatment_plan_id = ?',
        whereArgs: <Object?>[planId],
      );
      await _reactivateTimes(txn, planId, draft.reminderMinutes, now);
    });
  }

  Future<void> _reactivateTimes(
    Transaction txn,
    int planId,
    List<int> minutes,
    int now,
  ) async {
    for (final int minute in minutes) {
      final int changed = await txn.update(
        'reminder_times',
        <String, Object?>{'is_active': 1},
        where: 'treatment_plan_id = ? AND minute_of_day = ?',
        whereArgs: <Object?>[planId, minute],
      );
      if (changed == 0) {
        await txn.insert('reminder_times', <String, Object?>{
          'treatment_plan_id': planId,
          'minute_of_day': minute,
          'is_active': 1,
          'created_at_utc_ms': now,
        });
      }
    }
  }

  Future<void> _ensureDailyTimeLimit(
    Transaction txn, {
    required String requestedStartDate,
    required String requestedEndDate,
    required int requestedCount,
    int? excludingPlanId,
  }) async {
    final String exclusion =
        excludingPlanId == null ? '' : 'AND tp.treatment_plan_id <> ?';
    final List<Object?> arguments = <Object?>[
      requestedStartDate,
      requestedEndDate,
      if (excludingPlanId != null) excludingPlanId,
    ];
    final List<Map<String, Object?>> rows = await txn.rawQuery(
      '''
      SELECT
        tp.start_date,
        tp.end_date,
        COUNT(rt.reminder_time_id) AS daily_times
      FROM reminder_times rt
      JOIN treatment_plans tp
        ON tp.treatment_plan_id = rt.treatment_plan_id
      WHERE rt.is_active = 1
        AND tp.status = 'active'
        AND tp.end_date >= ?
        AND tp.start_date <= ?
        $exclusion
      GROUP BY tp.treatment_plan_id, tp.start_date, tp.end_date
      ''',
      arguments,
    );
    final bool exceeds = exceedsConcurrentDailyReminderLimit(
      existing: rows
          .map(
            (Map<String, Object?> row) => DailyReminderInterval(
              startDate: DateTime.parse(row['start_date']! as String),
              endDate: DateTime.parse(row['end_date']! as String),
              dailyTimes: row['daily_times']! as int,
            ),
          )
          .toList(growable: false),
      requested: DailyReminderInterval(
        startDate: DateTime.parse(requestedStartDate),
        endDate: DateTime.parse(requestedEndDate),
        dailyTimes: requestedCount,
      ),
      maximum: maximumActiveDailyTimes,
    );
    if (exceeds) {
      throw StateError(
        'The application supports at most $maximumActiveDailyTimes active '
        'daily reminder times.',
      );
    }
  }

  Future<List<TreatmentPlanRecord>> listActive() async {
    final Database db = await _appDatabase.database;
    final List<Map<String, Object?>> rows = await db.query(
      'treatment_plans',
      where: "status = 'active'",
      orderBy: 'start_date ASC, treatment_plan_id ASC',
    );
    return rows.map(TreatmentPlanRecord.fromMap).toList(growable: false);
  }

  Future<List<TreatmentSummary>> listAll() async {
    final Database db = await _appDatabase.database;
    await _markExpiredPlans(db);
    final List<Map<String, Object?>> rows = await db.rawQuery(
      '''
      SELECT
        tp.treatment_plan_id,
        tp.medicine_id,
        tp.medicine_strength_id,
        tp.start_date,
        tp.end_date,
        tp.status,
        m.entry_type,
        m.trade_name_ar AS medicine_name_ar,
        m.trade_name_en AS medicine_name_en,
        m.scientific_name_ar,
        m.scientific_name_en,
        COALESCE(ms.strength, m.strength) AS dose,
        m.image_file,
        m.user_image_path,
        g.name_ar AS group_name_ar,
        g.name_en AS group_name_en
      FROM treatment_plans tp
      JOIN medicines m
        ON m.medicine_id = tp.medicine_id
      LEFT JOIN medicine_strengths ms
        ON ms.strength_id = tp.medicine_strength_id
      JOIN medicine_group_memberships mgm
        ON mgm.medicine_id = m.medicine_id
       AND mgm.is_primary = 1
      JOIN medicine_groups g
        ON g.group_id = mgm.group_id
      ORDER BY
        CASE tp.status WHEN 'active' THEN 0 ELSE 1 END,
        tp.start_date ASC,
        tp.treatment_plan_id ASC
      ''',
    );

    final List<TreatmentSummary> treatments = <TreatmentSummary>[];
    for (final Map<String, Object?> row in rows) {
      final int planId = row['treatment_plan_id']! as int;
      final List<Map<String, Object?>> timeRows = await db.query(
        'reminder_times',
        columns: <String>['minute_of_day'],
        where: 'treatment_plan_id = ? AND is_active = 1',
        whereArgs: <Object?>[planId],
        orderBy: 'minute_of_day ASC',
      );
      final List<int> minutes = timeRows
          .map((Map<String, Object?> item) => item['minute_of_day']! as int)
          .toList(growable: false);
      treatments.add(TreatmentSummary.fromMap(row, minutes));
    }
    return treatments;
  }

  Future<List<MedicineStrength>> listStrengths(String medicineId) async {
    final Database db = await _appDatabase.database;
    final List<Map<String, Object?>> rows = await db.query(
      'medicine_strengths',
      columns: <String>[
        'strength_id',
        'strength',
        'sort_order AS strength_sort_order',
      ],
      where: 'medicine_id = ? AND is_active = 1',
      whereArgs: <Object?>[medicineId],
      orderBy: 'sort_order ASC, strength ASC',
    );
    return rows.map(MedicineStrength.fromMap).toList(growable: false);
  }

  Future<void> setMedicineUserImagePath(
    String medicineId,
    String? imagePath,
  ) async {
    final Database db = await _appDatabase.database;
    final int changed = await db.update(
      'medicines',
      <String, Object?>{
        'user_image_path': imagePath,
        'updated_at_utc_ms': DateTime.now().toUtc().millisecondsSinceEpoch,
      },
      where: 'medicine_id = ?',
      whereArgs: <Object?>[medicineId],
    );
    if (changed != 1) {
      throw StateError('The medicine was not found.');
    }
  }

  Future<void> _markExpiredPlans(Database db) async {
    final DateTime now = DateTime.now();
    final String today = _formatDate(DateTime(now.year, now.month, now.day));
    await db.update(
      'treatment_plans',
      <String, Object?>{
        'status': 'ended',
        'updated_at_utc_ms': DateTime.now().toUtc().millisecondsSinceEpoch,
      },
      where: "status = 'active' AND end_date < ?",
      whereArgs: <Object?>[today],
    );
  }

  String _formatDate(DateTime value) {
    final String month = value.month.toString().padLeft(2, '0');
    final String day = value.day.toString().padLeft(2, '0');
    return '${value.year.toString().padLeft(4, '0')}-$month-$day';
  }

  Future<void> delete(int planId) async {
    final Database db = await _appDatabase.database;
    final String? imageToDelete =
        await db.transaction<String?>((Transaction txn) async {
      final List<Map<String, Object?>> rows = await txn.query(
        'treatment_plans',
        columns: <String>['medicine_id'],
        where: 'treatment_plan_id = ?',
        whereArgs: <Object?>[planId],
        limit: 1,
      );
      if (rows.isEmpty) {
        return null;
      }
      final String medicineId = rows.single['medicine_id']! as String;
      final List<Map<String, Object?>> medicineRows = await txn.query(
        'medicines',
        columns: <String>['entry_type', 'user_image_path'],
        where: 'medicine_id = ?',
        whereArgs: <Object?>[medicineId],
        limit: 1,
      );
      await txn.delete(
        'treatment_plans',
        where: 'treatment_plan_id = ?',
        whereArgs: <Object?>[planId],
      );
      final int remainingPlans = Sqflite.firstIntValue(
            await txn.rawQuery(
              'SELECT COUNT(*) FROM treatment_plans WHERE medicine_id = ?',
              <Object?>[medicineId],
            ),
          ) ??
          0;
      if (remainingPlans == 0) {
        final int deleted = await txn.delete(
          'medicines',
          where: "medicine_id = ? AND entry_type = 'user'",
          whereArgs: <Object?>[medicineId],
        );
        if (deleted == 1 && medicineRows.isNotEmpty) {
          return medicineRows.single['user_image_path'] as String?;
        }
      }
      return null;
    });
    await _imageStorage.deleteImage(imageToDelete);
  }
}
