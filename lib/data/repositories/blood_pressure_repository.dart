import 'package:sqflite/sqflite.dart';

import '../../domain/models/blood_pressure_record.dart';
import '../database/app_database.dart';

class BloodPressureRepository {
  BloodPressureRepository({AppDatabase? appDatabase})
      : _appDatabase = appDatabase ?? AppDatabase.instance;

  final AppDatabase _appDatabase;

  Future<int> create({
    required int systolic,
    required int diastolic,
    required DateTime recordedAtLocal,
  }) async {
    _validateReading(systolic, diastolic, recordedAtLocal);
    final Database db = await _appDatabase.database;
    final int now = DateTime.now().toUtc().millisecondsSinceEpoch;
    return db.insert('blood_pressure_records', <String, Object?>{
      'systolic_mm_hg': systolic,
      'diastolic_mm_hg': diastolic,
      'recorded_at_utc_ms': recordedAtLocal.toUtc().millisecondsSinceEpoch,
      'created_at_utc_ms': now,
      'updated_at_utc_ms': now,
    });
  }

  Future<void> update({
    required int id,
    required int systolic,
    required int diastolic,
    required DateTime recordedAtLocal,
  }) async {
    _validateReading(systolic, diastolic, recordedAtLocal);
    final Database db = await _appDatabase.database;
    final int changed = await db.update(
      'blood_pressure_records',
      <String, Object?>{
        'systolic_mm_hg': systolic,
        'diastolic_mm_hg': diastolic,
        'recorded_at_utc_ms': recordedAtLocal.toUtc().millisecondsSinceEpoch,
        'updated_at_utc_ms': DateTime.now().toUtc().millisecondsSinceEpoch,
      },
      where: 'record_id = ?',
      whereArgs: <Object?>[id],
    );
    if (changed != 1) {
      throw StateError('Blood pressure record $id was not found.');
    }
  }

  Future<void> delete(int id) async {
    final Database db = await _appDatabase.database;
    final int changed = await db.delete(
      'blood_pressure_records',
      where: 'record_id = ?',
      whereArgs: <Object?>[id],
    );
    if (changed != 1) {
      throw StateError('Blood pressure record $id was not found.');
    }
  }

  Future<List<BloodPressureRecord>> listForLocalDay(DateTime dayLocal) async {
    final DateTime start = _localDay(dayLocal);
    final DateTime end = start.add(const Duration(days: 1));
    final Database db = await _appDatabase.database;
    final List<Map<String, Object?>> rows = await db.query(
      'blood_pressure_records',
      where: 'recorded_at_utc_ms >= ? AND recorded_at_utc_ms < ?',
      whereArgs: <Object?>[
        start.toUtc().millisecondsSinceEpoch,
        end.toUtc().millisecondsSinceEpoch,
      ],
      orderBy: 'recorded_at_utc_ms ASC, record_id ASC',
    );
    return rows.map(BloodPressureRecord.fromMap).toList(growable: false);
  }

  Future<List<DailyBloodPressureAverage>> listAveragesForWeek(
    DateTime weekStartLocal,
  ) async {
    final DateTime start = _localDay(weekStartLocal);
    final DateTime end = start.add(const Duration(days: 7));
    final Database db = await _appDatabase.database;
    final List<Map<String, Object?>> rows = await db.query(
      'blood_pressure_records',
      where: 'recorded_at_utc_ms >= ? AND recorded_at_utc_ms < ?',
      whereArgs: <Object?>[
        start.toUtc().millisecondsSinceEpoch,
        end.toUtc().millisecondsSinceEpoch,
      ],
      orderBy: 'recorded_at_utc_ms ASC, record_id ASC',
    );

    final Map<String, List<BloodPressureRecord>> byDay =
        <String, List<BloodPressureRecord>>{};
    for (final Map<String, Object?> row in rows) {
      final BloodPressureRecord record = BloodPressureRecord.fromMap(row);
      final String key = _dateKey(record.recordedAtLocal);
      byDay.putIfAbsent(key, () => <BloodPressureRecord>[]).add(record);
    }

    final List<DailyBloodPressureAverage> averages =
        <DailyBloodPressureAverage>[];
    for (int offset = 0; offset < 7; offset++) {
      final DateTime date = start.add(Duration(days: offset));
      final List<BloodPressureRecord> readings =
          byDay[_dateKey(date)] ?? <BloodPressureRecord>[];
      if (readings.isEmpty) {
        continue;
      }
      averages.add(
        DailyBloodPressureAverage(
          date: date,
          averageSystolic: readings
                  .map((BloodPressureRecord item) => item.systolic)
                  .reduce((int left, int right) => left + right) /
              readings.length,
          averageDiastolic: readings
                  .map((BloodPressureRecord item) => item.diastolic)
                  .reduce((int left, int right) => left + right) /
              readings.length,
          readingCount: readings.length,
        ),
      );
    }
    return averages;
  }

  void _validateReading(
    int systolic,
    int diastolic,
    DateTime recordedAtLocal,
  ) {
    if (systolic < 1 || systolic > 300) {
      throw ArgumentError.value(systolic, 'systolic');
    }
    if (diastolic < 1 || diastolic > 300) {
      throw ArgumentError.value(diastolic, 'diastolic');
    }
    if (systolic <= diastolic) {
      throw ArgumentError('Systolic pressure must exceed diastolic pressure.');
    }
    if (recordedAtLocal
        .isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
      throw ArgumentError('A blood pressure reading cannot be in the future.');
    }
  }

  DateTime _localDay(DateTime value) {
    final DateTime local = value.isUtc ? value.toLocal() : value;
    return DateTime(local.year, local.month, local.day);
  }

  String _dateKey(DateTime value) {
    final String month = value.month.toString().padLeft(2, '0');
    final String day = value.day.toString().padLeft(2, '0');
    return '${value.year.toString().padLeft(4, '0')}-$month-$day';
  }
}
