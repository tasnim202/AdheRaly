import '../data/catalog/catalog_importer.dart';
import '../data/database/app_database.dart';
import '../notifications/medication_notification_scheduler.dart';

class AppBootstrap {
  AppBootstrap({
    AppDatabase? database,
    CatalogImporter? catalogImporter,
  })  : _database = database ?? AppDatabase.instance,
        _catalogImporter = catalogImporter ?? CatalogImporter();

  final AppDatabase _database;
  final CatalogImporter _catalogImporter;

  Future<void> initialize() async {
    await _database.database;
    await _catalogImporter.importAsset(
      'assets/catalog/catalog.template.json',
      requireReleaseCatalog: true,
    );
    try {
      await MedicationNotificationScheduler.instance.initialize();
      await MedicationNotificationScheduler.instance.synchronizeIfPermitted();
    } on Object {
      // Notification setup must not prevent the local database from opening.
    }
  }
}
