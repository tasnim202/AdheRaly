import 'package:sqflite/sqflite.dart';

import '../../domain/models/manual_medication_schedule.dart';
import '../../domain/services/daily_reminder_limit.dart';
import '../catalog/search_normalizer.dart';
import '../database/app_database.dart';

class ManualMedicationRepository {
  ManualMedicationRepository({AppDatabase? appDatabase})
      : _appDatabase = appDatabase ?? AppDatabase.instance;

  static const int maximumActiveDailyTimes = 12;
  static const String userMedicinesGroupId = 'other_user_medicines';
  final AppDatabase _appDatabase;

  Future<int> createSchedule(ManualMedicationScheduleDraft draft) async {
    if (draft.groupId != userMedicinesGroupId) {
      throw ArgumentError.value(
        draft.groupId,
        'groupId',
        'Manual medicines must belong to the other medicines group.',
      );
    }
    final Database db = await _appDatabase.database;
    return db.transaction((Transaction txn) async {
      await _ensureGroupExists(txn, draft.groupId);
      await _ensureDailyTimeLimit(
        txn,
        requestedStartDate: draft.startDateSql,
        requestedEndDate: draft.endDateSql,
        requestedCount: draft.reminderMinutes.length,
      );

      final int now = DateTime.now().toUtc().millisecondsSinceEpoch;
      final String medicineId =
          'user_${DateTime.now().toUtc().microsecondsSinceEpoch}';
      final String name = draft.medicineName.trim();
      final String dose = draft.dose.trim();

      await txn.insert('medicines', <String, Object?>{
        'medicine_id': medicineId,
        'entry_type': 'user',
        'scientific_name_ar': name,
        'scientific_name_en': name,
        'trade_name_ar': name,
        'trade_name_en': name,
        'strength': dose,
        'dosage_form_ar': 'إدخال يدوي',
        'dosage_form_en': 'User entry',
        'description_ar': 'دواء أضافه المستخدم محلياً.',
        'description_en': 'Medicine added locally by the user.',
        'image_file': 'not_applicable',
        'user_image_path': draft.userImagePath,
        'source_name': 'User entry',
        'source_url': 'local://user/$medicineId',
        'review_status': 'draft',
        'reviewed_by': null,
        'reviewed_at': null,
        'image_permission_ref': 'not_applicable',
        'search_name_ar': normalizeArabicSearch('$name $dose'),
        'search_name_en': normalizeEnglishSearch('$name $dose'),
        'is_active': 1,
        'updated_at_utc_ms': now,
      });
      await txn.insert('medicine_group_memberships', <String, Object?>{
        'medicine_id': medicineId,
        'group_id': draft.groupId,
        'is_primary': 1,
      });

      final int planId = await txn.insert(
        'treatment_plans',
        <String, Object?>{
          'medicine_id': medicineId,
          'start_date': draft.startDateSql,
          'end_date': draft.endDateSql,
          'status': 'active',
          'created_at_utc_ms': now,
          'updated_at_utc_ms': now,
        },
      );
      for (final int minute in draft.reminderMinutes) {
        await txn.insert('reminder_times', <String, Object?>{
          'treatment_plan_id': planId,
          'minute_of_day': minute,
          'is_active': 1,
          'created_at_utc_ms': now,
        });
      }
      return planId;
    });
  }

  Future<void> _ensureGroupExists(Transaction txn, String groupId) async {
    final List<Map<String, Object?>> rows = await txn.query(
      'medicine_groups',
      columns: <String>['group_id'],
      where: 'group_id = ? AND is_active = 1',
      whereArgs: <Object?>[groupId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw StateError('The selected medicine group is not available.');
    }
  }

  Future<void> _ensureDailyTimeLimit(
    Transaction txn, {
    required String requestedStartDate,
    required String requestedEndDate,
    required int requestedCount,
  }) async {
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
      GROUP BY tp.treatment_plan_id, tp.start_date, tp.end_date
      ''',
      <Object?>[requestedStartDate, requestedEndDate],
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
}
