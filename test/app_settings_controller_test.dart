import 'package:flutter_test/flutter_test.dart';
import 'package:hypertension_reminder/app/app_settings_controller.dart';
import 'package:hypertension_reminder/data/repositories/app_settings_repository.dart';
import 'package:hypertension_reminder/domain/models/app_preferences.dart';

void main() {
  test('failed preference save rolls back before the next queued change',
      () async {
    final _FakeAppSettingsRepository repository =
        _FakeAppSettingsRepository(failFirstSave: true);
    final AppSettingsController controller = AppSettingsController(
      repository: repository,
    );
    addTearDown(controller.dispose);

    final Future<void> first = controller.setLanguage(AppLanguage.english);
    final Future<void> second = controller.setFontSize(AppFontSize.large);

    await expectLater(first, throwsA(isA<StateError>()));
    await second;

    expect(controller.language, AppLanguage.arabic);
    expect(controller.fontSize, AppFontSize.large);
    expect(repository.saved, hasLength(2));
    expect(repository.saved.first.language, AppLanguage.english);
    expect(repository.saved.last.language, AppLanguage.arabic);
    expect(repository.saved.last.fontSize, AppFontSize.large);
  });
}

class _FakeAppSettingsRepository extends AppSettingsRepository {
  _FakeAppSettingsRepository({required this.failFirstSave});

  final bool failFirstSave;
  final List<AppPreferences> saved = <AppPreferences>[];

  @override
  Future<void> save(AppPreferences preferences) async {
    saved.add(preferences);
    if (failFirstSave && saved.length == 1) {
      throw StateError('Simulated settings write failure.');
    }
  }
}
