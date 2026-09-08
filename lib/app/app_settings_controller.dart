import 'package:flutter/material.dart';

import '../data/repositories/app_settings_repository.dart';
import '../domain/models/app_preferences.dart';

class AppSettingsController extends ChangeNotifier {
  AppSettingsController({
    AppSettingsRepository? repository,
    AppPreferences initialPreferences = const AppPreferences.defaults(),
  })  : _repository = repository ?? AppSettingsRepository(),
        _preferences = initialPreferences;

  final AppSettingsRepository _repository;
  AppPreferences _preferences;
  Future<void> _saveQueue = Future<void>.value();

  AppPreferences get preferences => _preferences;
  AppLanguage get language => _preferences.language;
  AppFontSize get fontSize => _preferences.fontSize;
  AppThemePreference get themePreference => _preferences.themePreference;
  ThemeMode get themeMode => switch (themePreference) {
        AppThemePreference.system => ThemeMode.system,
        AppThemePreference.light => ThemeMode.light,
        AppThemePreference.dark => ThemeMode.dark,
      };
  Locale get locale => Locale(language.code);
  bool get isArabic => language == AppLanguage.arabic;

  Future<void> load() async {
    _preferences = await _repository.load();
    notifyListeners();
  }

  Future<void> setLanguage(AppLanguage language) async {
    await _enqueuePreferenceChange(
      (AppPreferences current) => AppPreferences(
        language: language,
        fontSize: current.fontSize,
        themePreference: current.themePreference,
      ),
    );
  }

  Future<void> setFontSize(AppFontSize fontSize) async {
    await _enqueuePreferenceChange(
      (AppPreferences current) => AppPreferences(
        language: current.language,
        fontSize: fontSize,
        themePreference: current.themePreference,
      ),
    );
  }

  Future<void> setThemePreference(
    AppThemePreference themePreference,
  ) async {
    await _enqueuePreferenceChange(
      (AppPreferences current) => AppPreferences(
        language: current.language,
        fontSize: current.fontSize,
        themePreference: themePreference,
      ),
    );
  }

  Future<void> _enqueuePreferenceChange(
    AppPreferences Function(AppPreferences current) change,
  ) {
    final Future<void> operation = _saveQueue.then((_) async {
      final AppPreferences previous = _preferences;
      final AppPreferences next = change(previous);
      if (_samePreferences(previous, next)) {
        return;
      }
      _preferences = next;
      notifyListeners();
      try {
        await _repository.save(next);
      } on Object {
        _preferences = previous;
        notifyListeners();
        rethrow;
      }
    });
    _saveQueue = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return operation;
  }

  bool _samePreferences(AppPreferences first, AppPreferences second) =>
      first.language == second.language &&
      first.fontSize == second.fontSize &&
      first.themePreference == second.themePreference;
}

class AppSettingsScope extends InheritedNotifier<AppSettingsController> {
  const AppSettingsScope({
    required AppSettingsController controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);

  static AppSettingsController of(BuildContext context) {
    final AppSettingsScope? scope =
        context.dependOnInheritedWidgetOfExactType<AppSettingsScope>();
    assert(scope != null, 'AppSettingsScope was not found.');
    return scope!.notifier!;
  }
}
