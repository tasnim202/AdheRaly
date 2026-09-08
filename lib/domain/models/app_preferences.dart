enum AppLanguage {
  arabic('ar'),
  english('en');

  const AppLanguage(this.code);

  final String code;

  static AppLanguage fromCode(String value) {
    return AppLanguage.values.firstWhere(
      (AppLanguage language) => language.code == value,
      orElse: () => AppLanguage.arabic,
    );
  }
}

enum AppFontSize {
  small(0.9),
  medium(1.0),
  large(1.15),
  extraLarge(1.3);

  const AppFontSize(this.scale);

  final double scale;

  static AppFontSize fromScale(double value) {
    return AppFontSize.values.reduce((AppFontSize current, AppFontSize next) {
      return (next.scale - value).abs() < (current.scale - value).abs()
          ? next
          : current;
    });
  }
}

enum AppThemePreference {
  system('system'),
  light('light'),
  dark('dark');

  const AppThemePreference(this.code);

  final String code;

  static AppThemePreference fromCode(String value) {
    return AppThemePreference.values.firstWhere(
      (AppThemePreference mode) => mode.code == value,
      orElse: () => AppThemePreference.system,
    );
  }
}

class AppPreferences {
  const AppPreferences({
    required this.language,
    required this.fontSize,
    required this.themePreference,
  });

  const AppPreferences.defaults()
      : language = AppLanguage.arabic,
        fontSize = AppFontSize.medium,
        themePreference = AppThemePreference.system;

  final AppLanguage language;
  final AppFontSize fontSize;
  final AppThemePreference themePreference;
}
