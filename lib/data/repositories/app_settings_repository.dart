import 'package:sqflite/sqflite.dart';

import '../../domain/models/app_preferences.dart';
import '../database/app_database.dart';

class AppSettingsRepository {
  AppSettingsRepository({AppDatabase? appDatabase})
      : _appDatabase = appDatabase ?? AppDatabase.instance;

  final AppDatabase _appDatabase;

  Future<AppPreferences> load() async {
    final Database db = await _appDatabase.database;
    final List<Map<String, Object?>> rows = await db.query(
      'app_settings',
      where: 'settings_id = 1',
      limit: 1,
    );
    if (rows.isEmpty) {
      return const AppPreferences.defaults();
    }
    final Map<String, Object?> row = rows.single;
    return AppPreferences(
      language: AppLanguage.fromCode(row['language_code']! as String),
      fontSize: AppFontSize.fromScale(
        (row['font_scale']! as num).toDouble(),
      ),
      themePreference: AppThemePreference.fromCode(
        row['theme_mode'] as String? ?? 'system',
      ),
    );
  }

  Future<void> save(AppPreferences preferences) async {
    final Database db = await _appDatabase.database;
    await db.insert(
      'app_settings',
      <String, Object?>{
        'settings_id': 1,
        'language_code': preferences.language.code,
        'font_scale': preferences.fontSize.scale,
        'theme_mode': preferences.themePreference.code,
        'updated_at_utc_ms': DateTime.now().toUtc().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
