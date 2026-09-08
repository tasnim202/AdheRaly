import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();
  static const int schemaVersion = 9;
  static const String databaseFileName = 'hypertension_reminder.db';

  Database? _database;
  Future<Database>? _opening;

  Future<Database> get database async {
    final Database? current = _database;
    if (current != null && current.isOpen) {
      return current;
    }

    final Future<Database>? inProgress = _opening;
    if (inProgress != null) {
      return inProgress;
    }

    final Future<Database> opening = _open();
    _opening = opening;
    try {
      final Database opened = await opening;
      _database = opened;
      return opened;
    } finally {
      _opening = null;
    }
  }

  Future<Database> _open() async {
    final String databasesDirectory = await getDatabasesPath();
    final String databasePath = p.join(databasesDirectory, databaseFileName);

    return openDatabase(
      databasePath,
      version: schemaVersion,
      onConfigure: (Database db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (Database db, int version) async {
        await _applyMigration(db, 'assets/database/migrations/001_initial.sql');
        await _applyMigration(
          db,
          'assets/database/migrations/003_medicine_strengths.sql',
        );
        await _applyMigration(
          db,
          'assets/database/migrations/004_app_settings.sql',
        );
        await _applyMigration(
          db,
          'assets/database/migrations/005_patient_blood_type.sql',
        );
        await _applyMigration(
          db,
          'assets/database/migrations/006_theme_mode.sql',
        );
        await _applyMigration(
          db,
          'assets/database/migrations/007_notification_reliability.sql',
        );
        await _applyMigration(
          db,
          'assets/database/migrations/008_user_medicine_images.sql',
        );
        await _applyMigration(
          db,
          'assets/database/migrations/009_blood_pressure_records.sql',
        );
      },
      onUpgrade: (Database db, int oldVersion, int newVersion) async {
        if (oldVersion < 1) {
          await _applyMigration(
            db,
            'assets/database/migrations/001_initial.sql',
          );
        }
        if (oldVersion < 2 && newVersion >= 2) {
          await _applyMigration(
            db,
            'assets/database/migrations/002_user_medicines.sql',
          );
        }
        if (oldVersion < 3 && newVersion >= 3) {
          await _applyMigration(
            db,
            'assets/database/migrations/003_medicine_strengths.sql',
          );
        }
        if (oldVersion < 4 && newVersion >= 4) {
          await _applyMigration(
            db,
            'assets/database/migrations/004_app_settings.sql',
          );
        }
        if (oldVersion < 5 && newVersion >= 5) {
          await _applyMigration(
            db,
            'assets/database/migrations/005_patient_blood_type.sql',
          );
        }
        if (oldVersion < 6 && newVersion >= 6) {
          await _applyMigration(
            db,
            'assets/database/migrations/006_theme_mode.sql',
          );
        }
        if (oldVersion < 7 && newVersion >= 7) {
          await _applyMigration(
            db,
            'assets/database/migrations/007_notification_reliability.sql',
          );
        }
        if (oldVersion < 8 && newVersion >= 8) {
          await _applyMigration(
            db,
            'assets/database/migrations/008_user_medicine_images.sql',
          );
        }
        if (oldVersion < 9 && newVersion >= 9) {
          await _applyMigration(
            db,
            'assets/database/migrations/009_blood_pressure_records.sql',
          );
        }
      },
      onDowngrade: (Database db, int oldVersion, int newVersion) {
        throw StateError(
          'Database downgrade is not supported: $oldVersion -> $newVersion',
        );
      },
    );
  }

  Future<void> _applyMigration(DatabaseExecutor db, String assetPath) async {
    final String source = await rootBundle.loadString(assetPath);
    final List<String> statements = source
        .split('-- statement-breakpoint')
        .map((String part) => part.trim())
        .where((String part) => part.isNotEmpty)
        .toList(growable: false);

    for (final String statement in statements) {
      await db.execute(statement);
    }
  }

  /// Deletes patient-owned data while preserving the reviewed medicine catalog.
  Future<void> clearAllUserData() async {
    final Database db = await database;
    await db.transaction((Transaction txn) async {
      await txn.delete('blood_pressure_records');
      await txn.delete('treatment_plans');
      await txn.delete(
        'medicines',
        where: "entry_type = 'user'",
      );
      await txn.update(
        'medicines',
        <String, Object?>{'user_image_path': null},
        where: "entry_type = 'catalog'",
      );
      await txn.delete('patient_profiles');
    });
  }

  Future<void> close() async {
    final Database? current = _database;
    _database = null;
    if (current != null && current.isOpen) {
      await current.close();
    }
  }
}
