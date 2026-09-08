import 'package:flutter/material.dart';

import 'adhera_brand.dart';

ThemeData buildAppTheme() => buildLightAppTheme();

ThemeData buildLightAppTheme() {
  final ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: AdheraBrand.green600,
    brightness: Brightness.light,
  ).copyWith(
    primary: AdheraBrand.green600,
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFFE5F0D9),
    onPrimaryContainer: const Color(0xFF173B12),
    secondary: AdheraBrand.green500,
    onSecondary: Colors.white,
    secondaryContainer: const Color(0xFFEDF5E5),
    onSecondaryContainer: const Color(0xFF2D4A25),
    surface: AdheraBrand.cream,
    onSurface: const Color(0xFF142014),
    surfaceContainerLow: const Color(0xFFFAF8EE),
    surfaceContainerHighest: const Color(0xFFEEF2DF),
    onSurfaceVariant: const Color(0xFF42503F),
    outline: const Color(0xFF87977D),
    outlineVariant: const Color(0xFFD8DCCF),
    error: const Color(0xFFB44B3F),
    onError: Colors.white,
    errorContainer: const Color(0xFFFFE5E0),
    onErrorContainer: const Color(0xFF6E241E),
  );
  return _buildTheme(
    scheme: scheme,
    scaffoldBackground: const Color(0xFFFAF8EE),
    statusColors: const AppStatusColors(
      info: Color(0xFF3E6A73),
      infoContainer: Color(0xFFE3F0F1),
      onInfoContainer: Color(0xFF274D54),
      success: Color(0xFF3E7B27),
      successContainer: Color(0xFFE5F0D9),
      onSuccessContainer: Color(0xFF234918),
      warning: Color(0xFFA36D18),
      warningContainer: Color(0xFFFFEECF),
      onWarningContainer: Color(0xFF68440E),
      danger: Color(0xFFB44B3F),
      dangerContainer: Color(0xFFFFE5E0),
      onDangerContainer: Color(0xFF732B24),
    ),
  );
}

ThemeData buildDarkAppTheme() {
  final ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: AdheraBrand.green200,
    brightness: Brightness.dark,
  ).copyWith(
    primary: AdheraBrand.green200,
    onPrimary: const Color(0xFF183511),
    primaryContainer: const Color(0xFF2E5924),
    onPrimaryContainer: const Color(0xFFDDF2CC),
    secondary: const Color(0xFFB9D6A4),
    onSecondary: const Color(0xFF20351B),
    secondaryContainer: const Color(0xFF344C2C),
    onSecondaryContainer: const Color(0xFFE2F2D5),
    surface: const Color(0xFF182018),
    onSurface: const Color(0xFFF0F2E8),
    surfaceContainerLow: const Color(0xFF1D261D),
    surfaceContainerHighest: const Color(0xFF2B372A),
    onSurfaceVariant: const Color(0xFFC9D2C2),
    outline: const Color(0xFF94A28C),
    outlineVariant: const Color(0xFF3D4A39),
    error: const Color(0xFFF1B8B5),
    onError: const Color(0xFF5D1C1B),
    errorContainer: const Color(0xFF512725),
    onErrorContainer: const Color(0xFFFFDAD7),
  );
  return _buildTheme(
    scheme: scheme,
    scaffoldBackground: const Color(0xFF111711),
    statusColors: const AppStatusColors(
      info: Color(0xFFB8E1F0),
      infoContainer: Color(0xFF1D3540),
      onInfoContainer: Color(0xFFB8E1F0),
      success: Color(0xFFC5E8AE),
      successContainer: Color(0xFF253D20),
      onSuccessContainer: Color(0xFFC5E8AE),
      warning: Color(0xFFF0D19A),
      warningContainer: Color(0xFF3A2E18),
      onWarningContainer: Color(0xFFF0D19A),
      danger: Color(0xFFF0BCB9),
      dangerContainer: Color(0xFF482825),
      onDangerContainer: Color(0xFFF0BCB9),
    ),
  );
}

ThemeData _buildTheme({
  required ColorScheme scheme,
  required Color scaffoldBackground,
  required AppStatusColors statusColors,
}) {
  final bool dark = scheme.brightness == Brightness.dark;
  final TextTheme baseText = ThemeData(
    brightness: scheme.brightness,
    useMaterial3: true,
  ).textTheme;
  final TextTheme textTheme = baseText.copyWith(
    headlineMedium: baseText.headlineMedium?.copyWith(
      fontSize: 28,
      height: 1.25,
      fontWeight: FontWeight.w800,
      color: scheme.onSurface,
    ),
    headlineSmall: baseText.headlineSmall?.copyWith(
      fontSize: 24,
      height: 1.3,
      fontWeight: FontWeight.w800,
      color: scheme.onSurface,
    ),
    titleLarge: baseText.titleLarge?.copyWith(
      fontSize: 21,
      height: 1.35,
      fontWeight: FontWeight.w800,
      color: scheme.onSurface,
    ),
    titleMedium: baseText.titleMedium?.copyWith(
      fontSize: 18,
      height: 1.4,
      fontWeight: FontWeight.w700,
      color: scheme.onSurface,
    ),
    titleSmall: baseText.titleSmall?.copyWith(
      fontSize: 16,
      height: 1.45,
      fontWeight: FontWeight.w700,
      color: scheme.onSurface,
    ),
    bodyLarge: baseText.bodyLarge?.copyWith(
      fontSize: 17,
      height: 1.55,
      color: scheme.onSurface,
    ),
    bodyMedium: baseText.bodyMedium?.copyWith(
      fontSize: 16,
      height: 1.5,
      color: scheme.onSurface,
    ),
    bodySmall: baseText.bodySmall?.copyWith(
      fontSize: 14,
      height: 1.45,
      color: scheme.onSurfaceVariant,
    ),
    labelLarge: baseText.labelLarge?.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w700,
    ),
  );
  final OutlineInputBorder inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: scheme.outlineVariant),
  );

  return ThemeData(
    colorScheme: scheme,
    brightness: scheme.brightness,
    scaffoldBackgroundColor: scaffoldBackground,
    textTheme: textTheme,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    useMaterial3: true,
    extensions: <ThemeExtension<dynamic>>[statusColors],
    appBarTheme: AppBarTheme(
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      backgroundColor: scaffoldBackground,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: textTheme.titleLarge,
      toolbarHeight: 64,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surface,
      surfaceTintColor: Colors.transparent,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: scheme.primary,
      textColor: scheme.onSurface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      minVerticalPadding: 12,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
      errorBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: scheme.error, width: 1.5),
      ),
      focusedErrorBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: scheme.error, width: 2),
      ),
      labelStyle: TextStyle(color: scheme.onSurfaceVariant),
      helperStyle: TextStyle(color: scheme.onSurfaceVariant, height: 1.4),
      prefixIconColor: scheme.primary,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 56),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: textTheme.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 56),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        side: BorderSide(color: scheme.outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: textTheme.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        textStyle: textTheme.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceContainerHighest,
      selectedColor: scheme.primaryContainer,
      labelStyle: textTheme.labelLarge,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      side: BorderSide(color: scheme.outlineVariant),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, thickness: 1),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      titleTextStyle: textTheme.titleLarge,
      contentTextStyle: textTheme.bodyLarge,
      actionsPadding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFFE1E9E7) : const Color(0xFF27312F),
      contentTextStyle: textTheme.bodyMedium?.copyWith(
        color: dark ? const Color(0xFF18211F) : Colors.white,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      elevation: 0,
      backgroundColor: scheme.surface,
      indicatorColor: scheme.primaryContainer,
      labelTextStyle: WidgetStatePropertyAll<TextStyle?>(textTheme.labelMedium),
      iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
        return IconThemeData(
          color: states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.onSurfaceVariant,
        );
      }),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith<Color?>((states) {
        return states.contains(WidgetState.selected)
            ? scheme.onPrimary
            : scheme.outline;
      }),
      trackColor: WidgetStateProperty.resolveWith<Color?>((states) {
        return states.contains(WidgetState.selected)
            ? scheme.primary
            : scheme.surfaceContainerHighest;
      }),
    ),
  );
}

@immutable
class AppStatusColors extends ThemeExtension<AppStatusColors> {
  const AppStatusColors({
    required this.info,
    required this.infoContainer,
    required this.onInfoContainer,
    required this.success,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.danger,
    required this.dangerContainer,
    required this.onDangerContainer,
  });

  final Color info;
  final Color infoContainer;
  final Color onInfoContainer;
  final Color success;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color warning;
  final Color warningContainer;
  final Color onWarningContainer;
  final Color danger;
  final Color dangerContainer;
  final Color onDangerContainer;

  @override
  AppStatusColors copyWith({
    Color? info,
    Color? infoContainer,
    Color? onInfoContainer,
    Color? success,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? warning,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? danger,
    Color? dangerContainer,
    Color? onDangerContainer,
  }) {
    return AppStatusColors(
      info: info ?? this.info,
      infoContainer: infoContainer ?? this.infoContainer,
      onInfoContainer: onInfoContainer ?? this.onInfoContainer,
      success: success ?? this.success,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      warning: warning ?? this.warning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      danger: danger ?? this.danger,
      dangerContainer: dangerContainer ?? this.dangerContainer,
      onDangerContainer: onDangerContainer ?? this.onDangerContainer,
    );
  }

  @override
  AppStatusColors lerp(covariant AppStatusColors? other, double t) {
    if (other == null) {
      return this;
    }
    return AppStatusColors(
      info: Color.lerp(info, other.info, t)!,
      infoContainer: Color.lerp(infoContainer, other.infoContainer, t)!,
      onInfoContainer: Color.lerp(onInfoContainer, other.onInfoContainer, t)!,
      success: Color.lerp(success, other.success, t)!,
      successContainer:
          Color.lerp(successContainer, other.successContainer, t)!,
      onSuccessContainer:
          Color.lerp(onSuccessContainer, other.onSuccessContainer, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningContainer:
          Color.lerp(warningContainer, other.warningContainer, t)!,
      onWarningContainer:
          Color.lerp(onWarningContainer, other.onWarningContainer, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerContainer: Color.lerp(dangerContainer, other.dangerContainer, t)!,
      onDangerContainer:
          Color.lerp(onDangerContainer, other.onDangerContainer, t)!,
    );
  }
}

extension AppThemeContext on BuildContext {
  AppStatusColors get statusColors =>
      Theme.of(this).extension<AppStatusColors>()!;

  Color get mutedTextColor => Theme.of(this).colorScheme.onSurfaceVariant;
}
