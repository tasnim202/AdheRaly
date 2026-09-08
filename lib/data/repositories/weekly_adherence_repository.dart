import 'package:sqflite/sqflite.dart';

import '../../domain/models/weekly_adherence.dart';
import '../database/app_database.dart';
import 'dose_event_repository.dart';

class WeeklyAdherenceRepository {
  WeeklyAdherenceRepository({
    AppDatabase? appDatabase,
    DoseEventRepository? doseEventRepository,
  })  : _appDatabase = appDatabase ?? AppDatabase.instance,
        _doseEvents = doseEventRepository ?? DoseEventRepository();

  final AppDatabase _appDatabase;
  final DoseEventRepository _doseEvents;

  Future<List<WeeklyAdherenceDay>> loadCurrentWeek(DateTime nowLocal) async {
    final DateTime local = nowLocal.isUtc ? nowLocal.toLocal() : nowLocal;
    final DateTime today = DateTime(local.year, local.month, local.day);
    final DateTime weekStart = today.subtract(
      Duration(days: today.weekday % DateTime.daysPerWeek),
    );
    final DateTime weekEnd = weekStart.add(const Duration(days: 6));

    await _doseEvents.markOverdueAsMissed(
      local.toUtc().subtract(const Duration(hours: 1)),
    );

    final Database db = await _appDatabase.database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      '''
      SELECT
        local_date,
        COUNT(*) AS total_doses,
        SUM(CASE WHEN status = 'taken' THEN 1 ELSE 0 END) AS taken_doses,
        SUM(CASE WHEN status = 'missed' THEN 1 ELSE 0 END) AS missed_doses
      FROM dose_events
      WHERE local_date BETWEEN ? AND ?
      GROUP BY local_date
      ORDER BY local_date ASC
      ''',
      <Object?>[_dateKey(weekStart), _dateKey(weekEnd)],
    );
    final Map<String, Map<String, Object?>> byDate =
        <String, Map<String, Object?>>{
      for (final Map<String, Object?> row in rows)
        row['local_date']! as String: row,
    };

    return List<WeeklyAdherenceDay>.generate(7, (int offset) {
      final DateTime date = weekStart.add(Duration(days: offset));
      final Map<String, Object?>? row = byDate[_dateKey(date)];
      return WeeklyAdherenceDay(
        date: date,
        totalDoses: (row?['total_doses'] as int?) ?? 0,
        takenDoses: (row?['taken_doses'] as int?) ?? 0,
        missedDoses: (row?['missed_doses'] as int?) ?? 0,
      );
    }, growable: false);
  }

  String _dateKey(DateTime value) {
    final String month = value.month.toString().padLeft(2, '0');
    final String day = value.day.toString().padLeft(2, '0');
    return '${value.year.toString().padLeft(4, '0')}-$month-$day';
  }
}
