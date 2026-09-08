import 'package:sqflite/sqflite.dart';

import '../../domain/models/patient_profile.dart';
import '../database/app_database.dart';

class ProfileRepository {
  ProfileRepository({AppDatabase? appDatabase})
      : _appDatabase = appDatabase ?? AppDatabase.instance;

  final AppDatabase _appDatabase;

  Future<PatientProfile?> getProfile() async {
    final Database db = await _appDatabase.database;
    final List<Map<String, Object?>> rows = await db.query(
      'patient_profiles',
      where: 'profile_id = 1',
      limit: 1,
    );
    return rows.isEmpty ? null : PatientProfile.fromMap(rows.single);
  }

  Future<void> save(PatientProfile profile) async {
    final String name = profile.displayName.trim();
    final DateTime birthDate = DateTime(
      profile.dateOfBirth.year,
      profile.dateOfBirth.month,
      profile.dateOfBirth.day,
    );
    final DateTime today = DateTime.now();
    if (name.isEmpty || name.length > 100) {
      throw ArgumentError('The profile name must contain 1 to 100 characters.');
    }
    if (birthDate.isAfter(DateTime(today.year, today.month, today.day))) {
      throw ArgumentError('The date of birth cannot be in the future.');
    }

    final Database db = await _appDatabase.database;
    final int now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final String dateOfBirth = _formatDate(birthDate);
    await db.transaction((Transaction txn) async {
      final int updated = await txn.update(
        'patient_profiles',
        <String, Object?>{
          'display_name': name,
          'date_of_birth': dateOfBirth,
          'gender': profile.gender?.name,
          'blood_type': profile.bloodType?.label,
          'updated_at_utc_ms': now,
        },
        where: 'profile_id = 1',
      );
      if (updated == 0) {
        await txn.insert('patient_profiles', <String, Object?>{
          'profile_id': 1,
          'display_name': name,
          'date_of_birth': dateOfBirth,
          'gender': profile.gender?.name,
          'blood_type': profile.bloodType?.label,
          'created_at_utc_ms': now,
          'updated_at_utc_ms': now,
        });
      }
    });
  }

  Future<void> delete() async {
    final Database db = await _appDatabase.database;
    await db.delete('patient_profiles', where: 'profile_id = 1');
  }

  String _formatDate(DateTime value) {
    final String month = value.month.toString().padLeft(2, '0');
    final String day = value.day.toString().padLeft(2, '0');
    return '${value.year.toString().padLeft(4, '0')}-$month-$day';
  }
}
