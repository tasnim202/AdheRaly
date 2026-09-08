import 'package:sqflite/sqflite.dart';

import '../../domain/models/dose_record.dart';
import '../database/app_database.dart';

class DoseEventRepository {
  DoseEventRepository({AppDatabase? appDatabase})
      : _appDatabase = appDatabase ?? AppDatabase.instance;

  final AppDatabase _appDatabase;

  Future<List<DoseRecord>> prepareToday(DateTime nowLocal) async {
    final DateTime local = nowLocal.isUtc ? nowLocal.toLocal() : nowLocal;
    await prepareWindow(
      startLocal: local,
      days: 1,
      timezoneId: local.timeZoneName,
    );
    await markOverdueAsMissed(
      local.toUtc().subtract(const Duration(hours: 1)),
    );
    return listForLocalDate(_formatLocalDate(local));
  }

  Future<List<DoseRecord>> prepareWindow({
    required DateTime startLocal,
    required int days,
    required String timezoneId,
    bool rebuildPending = false,
  }) async {
    if (days < 1 || days > 31) {
      throw ArgumentError.value(days, 'days', 'Must be between 1 and 31.');
    }
    if (timezoneId.trim().isEmpty) {
      throw ArgumentError.value(
        timezoneId,
        'timezoneId',
        'Cannot be empty.',
      );
    }
    final DateTime local = startLocal.isUtc ? startLocal.toLocal() : startLocal;
    final DateTime firstDay = DateTime(local.year, local.month, local.day);
    final DateTime lastDay = firstDay.add(Duration(days: days - 1));
    final String firstDate = _formatLocalDate(firstDay);
    final String lastDate = _formatLocalDate(lastDay);
    final Database db = await _appDatabase.database;
    await db.transaction((Transaction txn) async {
      final int createdAt = DateTime.now().toUtc().millisecondsSinceEpoch;
      for (int offset = 0; offset < days; offset++) {
        final DateTime day = firstDay.add(Duration(days: offset));
        final String localDate = _formatLocalDate(day);
        final List<Map<String, Object?>> schedules = await txn.rawQuery(
          '''
          SELECT
            tp.treatment_plan_id,
            rt.reminder_time_id,
            rt.minute_of_day
          FROM treatment_plans tp
          JOIN reminder_times rt
            ON rt.treatment_plan_id = tp.treatment_plan_id
          WHERE tp.status = 'active'
            AND rt.is_active = 1
            AND tp.start_date <= ?
            AND tp.end_date >= ?
          ORDER BY rt.minute_of_day ASC
          ''',
          <Object?>[localDate, localDate],
        );
        for (final Map<String, Object?> schedule in schedules) {
          final int minute = schedule['minute_of_day']! as int;
          final DateTime scheduledLocal = DateTime(
            day.year,
            day.month,
            day.day,
            minute ~/ 60,
            minute % 60,
          );
          await txn.insert(
            'dose_events',
            <String, Object?>{
              'treatment_plan_id': schedule['treatment_plan_id'],
              'reminder_time_id': schedule['reminder_time_id'],
              'local_date': localDate,
              'timezone_id': timezoneId,
              'scheduled_for_utc_ms':
                  scheduledLocal.toUtc().millisecondsSinceEpoch,
              'status': 'pending',
              'created_at_utc_ms': createdAt,
              'updated_at_utc_ms': createdAt,
            },
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
      }
    });
    return listPendingBetween(
      firstDate,
      lastDate,
      timezoneId: rebuildPending ? timezoneId : null,
    );
  }

  Future<void> cleanupObsoletePendingWindow({
    required DateTime startLocal,
    required int days,
    required String timezoneId,
    required bool removeDifferentTimezone,
  }) async {
    final DateTime local = startLocal.isUtc ? startLocal.toLocal() : startLocal;
    final DateTime firstDay = DateTime(local.year, local.month, local.day);
    final String firstDate = _formatLocalDate(firstDay);
    final String lastDate = _formatLocalDate(
      firstDay.add(Duration(days: days - 1)),
    );
    final Database db = await _appDatabase.database;
    await db.rawDelete(
      '''
      DELETE FROM dose_events
      WHERE status = 'pending'
        AND local_date BETWEEN ? AND ?
        AND (
          NOT EXISTS (
            SELECT 1
            FROM treatment_plans tp
            JOIN reminder_times rt
              ON rt.treatment_plan_id = tp.treatment_plan_id
            WHERE tp.treatment_plan_id = dose_events.treatment_plan_id
              AND rt.reminder_time_id = dose_events.reminder_time_id
              AND tp.status = 'active'
              AND rt.is_active = 1
              AND tp.start_date <= dose_events.local_date
              AND tp.end_date >= dose_events.local_date
          )
          OR (
            ? = 1
            AND timezone_id <> ?
            AND snoozed_until_utc_ms IS NULL
          )
        )
      ''',
      <Object?>[
        firstDate,
        lastDate,
        removeDifferentTimezone ? 1 : 0,
        timezoneId,
      ],
    );
  }

  Future<int> ensurePending({
    required int treatmentPlanId,
    required int reminderTimeId,
    required String localDate,
    required String timezoneId,
    required DateTime scheduledForUtc,
  }) async {
    if (!scheduledForUtc.isUtc) {
      throw ArgumentError('scheduledForUtc must be a UTC DateTime.');
    }
    final Database db = await _appDatabase.database;
    final int scheduledMs = scheduledForUtc.millisecondsSinceEpoch;
    final int now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await db.insert(
      'dose_events',
      <String, Object?>{
        'treatment_plan_id': treatmentPlanId,
        'reminder_time_id': reminderTimeId,
        'local_date': localDate,
        'timezone_id': timezoneId,
        'scheduled_for_utc_ms': scheduledMs,
        'status': 'pending',
        'created_at_utc_ms': now,
        'updated_at_utc_ms': now,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    final List<Map<String, Object?>> rows = await db.query(
      'dose_events',
      columns: <String>['dose_event_id'],
      where: 'reminder_time_id = ? AND scheduled_for_utc_ms = ?',
      whereArgs: <Object?>[reminderTimeId, scheduledMs],
      limit: 1,
    );
    return rows.single['dose_event_id']! as int;
  }

  Future<void> markTaken(int doseEventId, DateTime takenAtUtc) async {
    if (!takenAtUtc.isUtc) {
      throw ArgumentError('takenAtUtc must be a UTC DateTime.');
    }
    final Database db = await _appDatabase.database;
    final int changed = await db.update(
      'dose_events',
      <String, Object?>{
        'status': 'taken',
        'taken_at_utc_ms': takenAtUtc.millisecondsSinceEpoch,
        'updated_at_utc_ms': DateTime.now().toUtc().millisecondsSinceEpoch,
      },
      where: "dose_event_id = ? AND status = 'pending'",
      whereArgs: <Object?>[doseEventId],
    );
    if (changed != 1) {
      throw StateError('Only a pending dose can be marked as taken.');
    }
  }

  /// Removes pending events that were generated in a previous device timezone.
  ///
  /// Snoozed events are kept because their snooze deadline is an intentional
  /// absolute instant. This must run before overdue events are marked missed,
  /// otherwise a timezone change can create a phantom missed dose.
  Future<int> deletePendingFromOtherTimeZones(String timezoneId) async {
    if (timezoneId.trim().isEmpty) {
      throw ArgumentError.value(
        timezoneId,
        'timezoneId',
        'Cannot be empty.',
      );
    }
    final Database db = await _appDatabase.database;
    return db.delete(
      'dose_events',
      where: "status = 'pending' AND timezone_id <> ? "
          'AND snoozed_until_utc_ms IS NULL',
      whereArgs: <Object?>[timezoneId],
    );
  }

  Future<int> markOverdueAsMissed(DateTime cutoffUtc) async {
    if (!cutoffUtc.isUtc) {
      throw ArgumentError('cutoffUtc must be a UTC DateTime.');
    }
    final Database db = await _appDatabase.database;
    return db.update(
      'dose_events',
      <String, Object?>{
        'status': 'missed',
        'updated_at_utc_ms': DateTime.now().toUtc().millisecondsSinceEpoch,
      },
      where: "status = 'pending' "
          'AND COALESCE(snoozed_until_utc_ms, scheduled_for_utc_ms) <= ?',
      whereArgs: <Object?>[cutoffUtc.millisecondsSinceEpoch],
    );
  }

  Future<SnoozeRegistration> registerSnooze({
    required int doseEventId,
    required DateTime snoozedAtUtc,
    required DateTime snoozedUntilUtc,
  }) async {
    if (!snoozedAtUtc.isUtc) {
      throw ArgumentError('snoozedAtUtc must be a UTC DateTime.');
    }
    if (!snoozedUntilUtc.isUtc || !snoozedUntilUtc.isAfter(snoozedAtUtc)) {
      throw ArgumentError(
        'snoozedUntilUtc must be a UTC DateTime after snoozedAtUtc.',
      );
    }
    final Database db = await _appDatabase.database;
    final List<Map<String, Object?>> beforeRows = await db.query(
      'dose_events',
      columns: <String>[
        'status',
        'scheduled_for_utc_ms',
        'snooze_count',
        'last_snoozed_at_utc_ms',
        'snoozed_until_utc_ms',
      ],
      where: 'dose_event_id = ?',
      whereArgs: <Object?>[doseEventId],
      limit: 1,
    );
    if (beforeRows.isEmpty ||
        beforeRows.single['status'] != 'pending' ||
        (beforeRows.single['snooze_count']! as int) >= 3) {
      throw StateError('The dose cannot be snoozed again.');
    }
    final Map<String, Object?> before = beforeRows.single;
    final int currentDueMs =
        (before['snoozed_until_utc_ms'] as int?) ??
            before['scheduled_for_utc_ms']! as int;
    if (currentDueMs > snoozedAtUtc.millisecondsSinceEpoch) {
      throw StateError('The dose is not due yet.');
    }
    final int previousCount = before['snooze_count']! as int;
    final int changed = await db.rawUpdate(
      '''
      UPDATE dose_events
      SET snooze_count = snooze_count + 1,
          last_snoozed_at_utc_ms = ?,
          snoozed_until_utc_ms = ?,
          updated_at_utc_ms = ?
      WHERE dose_event_id = ?
        AND status = 'pending'
        AND snooze_count = ?
        AND COALESCE(snoozed_until_utc_ms, scheduled_for_utc_ms) <= ?
      ''',
      <Object?>[
        snoozedAtUtc.millisecondsSinceEpoch,
        snoozedUntilUtc.millisecondsSinceEpoch,
        DateTime.now().toUtc().millisecondsSinceEpoch,
        doseEventId,
        previousCount,
        snoozedAtUtc.millisecondsSinceEpoch,
      ],
    );
    if (changed != 1) {
      throw StateError('The dose cannot be snoozed again.');
    }
    return SnoozeRegistration(
      doseEventId: doseEventId,
      previousCount: previousCount,
      newCount: previousCount + 1,
      previousLastSnoozedAtUtcMs: before['last_snoozed_at_utc_ms'] as int?,
      previousSnoozedUntilUtcMs: before['snoozed_until_utc_ms'] as int?,
      snoozedAtUtcMs: snoozedAtUtc.millisecondsSinceEpoch,
      snoozedUntilUtcMs: snoozedUntilUtc.millisecondsSinceEpoch,
    );
  }

  Future<void> rollbackSnooze(SnoozeRegistration registration) async {
    final Database db = await _appDatabase.database;
    await db.update(
      'dose_events',
      <String, Object?>{
        'snooze_count': registration.previousCount,
        'last_snoozed_at_utc_ms': registration.previousLastSnoozedAtUtcMs,
        'snoozed_until_utc_ms': registration.previousSnoozedUntilUtcMs,
        'updated_at_utc_ms': DateTime.now().toUtc().millisecondsSinceEpoch,
      },
      where: "dose_event_id = ? AND status = 'pending' "
          'AND snooze_count = ? AND last_snoozed_at_utc_ms = ? '
          'AND snoozed_until_utc_ms = ?',
      whereArgs: <Object?>[
        registration.doseEventId,
        registration.newCount,
        registration.snoozedAtUtcMs,
        registration.snoozedUntilUtcMs,
      ],
    );
  }

  Future<List<DoseRecord>> listForLocalDate(String localDate) async {
    final Database db = await _appDatabase.database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      '''
      SELECT
        de.dose_event_id,
        de.treatment_plan_id,
        de.reminder_time_id,
        de.scheduled_for_utc_ms,
        de.status,
        de.snooze_count,
        de.last_snoozed_at_utc_ms,
        de.snoozed_until_utc_ms,
        m.medicine_id,
        m.scientific_name_ar,
        m.scientific_name_en,
        m.trade_name_ar,
        m.trade_name_en,
        COALESCE(ms.strength, m.strength) AS dose,
        m.image_file,
        m.user_image_path
      FROM dose_events de
      JOIN treatment_plans tp
        ON tp.treatment_plan_id = de.treatment_plan_id
      JOIN medicines m
        ON m.medicine_id = tp.medicine_id
      LEFT JOIN medicine_strengths ms
        ON ms.strength_id = tp.medicine_strength_id
      WHERE de.local_date = ?
        AND (
          de.status <> 'pending'
          OR (
            tp.status = 'active'
            AND tp.start_date <= de.local_date
            AND tp.end_date >= de.local_date
            AND EXISTS (
              SELECT 1
              FROM reminder_times rt
              WHERE rt.treatment_plan_id = de.treatment_plan_id
                AND rt.reminder_time_id = de.reminder_time_id
                AND rt.is_active = 1
            )
          )
        )
      ORDER BY de.scheduled_for_utc_ms ASC, de.dose_event_id ASC
      ''',
      <Object?>[localDate],
    );
    return rows.map(DoseRecord.fromMap).toList(growable: false);
  }

  Future<DoseRecord?> getById(int doseEventId) async {
    final Database db = await _appDatabase.database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      '''
      SELECT
        de.dose_event_id,
        de.treatment_plan_id,
        de.reminder_time_id,
        de.scheduled_for_utc_ms,
        de.status,
        de.snooze_count,
        de.last_snoozed_at_utc_ms,
        de.snoozed_until_utc_ms,
        m.medicine_id,
        m.scientific_name_ar,
        m.scientific_name_en,
        m.trade_name_ar,
        m.trade_name_en,
        COALESCE(ms.strength, m.strength) AS dose,
        m.image_file,
        m.user_image_path
      FROM dose_events de
      JOIN treatment_plans tp
        ON tp.treatment_plan_id = de.treatment_plan_id
      JOIN medicines m
        ON m.medicine_id = tp.medicine_id
      LEFT JOIN medicine_strengths ms
        ON ms.strength_id = tp.medicine_strength_id
      WHERE de.dose_event_id = ?
        AND (
          de.status <> 'pending'
          OR (
            tp.status = 'active'
            AND tp.start_date <= de.local_date
            AND tp.end_date >= de.local_date
            AND EXISTS (
              SELECT 1
              FROM reminder_times rt
              WHERE rt.treatment_plan_id = de.treatment_plan_id
                AND rt.reminder_time_id = de.reminder_time_id
                AND rt.is_active = 1
            )
          )
        )
      LIMIT 1
      ''',
      <Object?>[doseEventId],
    );
    return rows.isEmpty ? null : DoseRecord.fromMap(rows.single);
  }

  Future<List<DoseRecord>> listPendingBetween(
    String firstLocalDate,
    String lastLocalDate, {
    String? timezoneId,
  }) async {
    final Database db = await _appDatabase.database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      '''
      SELECT
        de.dose_event_id,
        de.treatment_plan_id,
        de.reminder_time_id,
        de.scheduled_for_utc_ms,
        de.status,
        de.snooze_count,
        de.last_snoozed_at_utc_ms,
        de.snoozed_until_utc_ms,
        m.medicine_id,
        m.scientific_name_ar,
        m.scientific_name_en,
        m.trade_name_ar,
        m.trade_name_en,
        COALESCE(ms.strength, m.strength) AS dose,
        m.image_file,
        m.user_image_path
      FROM dose_events de
      JOIN treatment_plans tp
        ON tp.treatment_plan_id = de.treatment_plan_id
      JOIN medicines m
        ON m.medicine_id = tp.medicine_id
      LEFT JOIN medicine_strengths ms
        ON ms.strength_id = tp.medicine_strength_id
      WHERE de.status = 'pending'
        AND de.local_date BETWEEN ? AND ?
        AND tp.status = 'active'
        AND tp.start_date <= de.local_date
        AND tp.end_date >= de.local_date
        AND EXISTS (
          SELECT 1
          FROM reminder_times rt
          WHERE rt.treatment_plan_id = de.treatment_plan_id
            AND rt.reminder_time_id = de.reminder_time_id
            AND rt.is_active = 1
        )
        ${timezoneId == null ? '' : 'AND (de.timezone_id = ? OR de.snoozed_until_utc_ms IS NOT NULL)'}
      ORDER BY de.scheduled_for_utc_ms ASC, de.dose_event_id ASC
      ''',
      <Object?>[
        firstLocalDate,
        lastLocalDate,
        if (timezoneId != null) timezoneId,
      ],
    );
    return rows.map(DoseRecord.fromMap).toList(growable: false);
  }

  String _formatLocalDate(DateTime value) {
    final String month = value.month.toString().padLeft(2, '0');
    final String day = value.day.toString().padLeft(2, '0');
    return '${value.year.toString().padLeft(4, '0')}-$month-$day';
  }
}

class SnoozeRegistration {
  const SnoozeRegistration({
    required this.doseEventId,
    required this.previousCount,
    required this.newCount,
    required this.previousLastSnoozedAtUtcMs,
    required this.previousSnoozedUntilUtcMs,
    required this.snoozedAtUtcMs,
    required this.snoozedUntilUtcMs,
  });

  final int doseEventId;
  final int previousCount;
  final int newCount;
  final int? previousLastSnoozedAtUtcMs;
  final int? previousSnoozedUntilUtcMs;
  final int snoozedAtUtcMs;
  final int snoozedUntilUtcMs;
}
