import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hypertension_reminder/app/app_settings_controller.dart';
import 'package:hypertension_reminder/app/app_theme.dart';
import 'package:hypertension_reminder/data/repositories/profile_repository.dart';
import 'package:hypertension_reminder/domain/models/app_preferences.dart';
import 'package:hypertension_reminder/domain/models/dose_record.dart';
import 'package:hypertension_reminder/domain/models/patient_profile.dart';
import 'package:hypertension_reminder/l10n/app_strings.dart';
import 'package:hypertension_reminder/presentation/profile/profile_settings_screen.dart';
import 'package:hypertension_reminder/presentation/today/dose_details_screen.dart';
import 'package:hypertension_reminder/presentation/today/today_doses_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('core labels are available in Arabic and English', () {
    expect(AppStrings(true).text('todayDoses'), 'جرعات اليوم');
    expect(AppStrings(false).text('todayDoses'), "Today's doses");
    expect(AppStrings(true).text('remindMeInFiveMinutes'), contains('5'));
    expect(AppStrings(false).text('remindMeInFiveMinutes'), contains('5'));
    expect(AppStrings(true).text('themeDark'), 'داكن');
    expect(AppStrings(false).text('themeDark'), 'Dark');
    expect(AppStrings(true).text('treatmentsTab'), 'العلاجات');
    expect(AppStrings(false).text('treatmentsTab'), 'Treatment');
    expect(AppStrings(true).text('dosesForToday'), 'جرعات لهذا اليوم');
    expect(AppStrings(true).text('bloodPressureTab'), 'سجل الضغط');
    expect(AppStrings(false).text('bloodPressureTab'), 'BP');
    expect(
      AppStrings(false).text('medicineSearchHint'),
      'Search by trade or scientific name',
    );
  });

  test('light and dark themes expose calm accessible status colors', () {
    final ThemeData light = buildLightAppTheme();
    final ThemeData dark = buildDarkAppTheme();

    expect(light.brightness, Brightness.light);
    expect(dark.brightness, Brightness.dark);
    expect(
      dark.extension<AppStatusColors>()?.warningContainer,
      isNot(light.extension<AppStatusColors>()?.warningContainer),
    );
  });

  testWidgets('today dose card supports narrow screen and large English text',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final DoseRecord dose = _sampleDose(
      tradeNameEn: 'A very long medicine trade name for accessibility',
      scheduledOffset: const Duration(hours: 1),
    );

    await _pumpLocalized(
      tester,
      language: AppLanguage.english,
      child: TodayDosesContent(
        doses: <DoseRecord>[dose],
        onRefresh: () async {},
        onOpenDose: (_) {},
      ),
    );

    await tester.scrollUntilVisible(
      find.text('View dose details'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('View dose details'), findsOneWidget);
    expect(
      tester.getSize(find.byType(OutlinedButton).first).height,
      greaterThanOrEqualTo(52),
    );
    expect(
      find.bySemanticsLabel(
        RegExp('A very long medicine trade name for accessibility'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Arabic dose details support large text and touch targets',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await _pumpLocalized(
      tester,
      language: AppLanguage.arabic,
      child: DoseDetailsContent(
        dose: _sampleDose(),
        updating: false,
        onMarkTaken: () {},
        onSnooze: () {},
      ),
    );

    await tester.scrollUntilVisible(
      find.byType(FilledButton),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('أخذت الدواء'), findsOneWidget);
    expect(
      tester.getSize(find.byType(FilledButton)).height,
      greaterThanOrEqualTo(52),
    );
  });

  testWidgets('profile choices reflow on a narrow large-text screen',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await _pumpLocalized(
      tester,
      language: AppLanguage.english,
      child: ProfileSettingsScreen(
        repository: ProfileRepository(),
        initialProfile: PatientProfile.fromAge(
          displayName: 'Test patient',
          age: 65,
        ),
        onProfileChanged: () async {},
      ),
    );

    final Finder darkThemeChoice = find.byKey(
      const ValueKey<String>('theme-choice-dark'),
    );
    expect(find.text('AdheRaly'), findsOneWidget);
    await tester.scrollUntilVisible(
      darkThemeChoice,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
    expect(darkThemeChoice, findsOneWidget);
    expect(find.byType(DropdownButtonFormField), findsNothing);
  });
}

Future<void> _pumpLocalized(
  WidgetTester tester, {
  required AppLanguage language,
  required Widget child,
}) async {
  final AppSettingsController controller = AppSettingsController(
    initialPreferences: AppPreferences(
      language: language,
      fontSize: AppFontSize.extraLarge,
      themePreference: AppThemePreference.system,
    ),
  );
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    AppSettingsScope(
      controller: controller,
      child: MaterialApp(
        locale: Locale(language.code),
        supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: buildAppTheme(),
        builder: (BuildContext context, Widget? appChild) {
          final MediaQueryData media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(textScaler: const TextScaler.linear(2)),
            child: appChild ?? const SizedBox.shrink(),
          );
        },
        home: Scaffold(body: child),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

DoseRecord _sampleDose({
  String tradeNameEn = 'Amlor',
  Duration scheduledOffset = const Duration(minutes: -1),
}) {
  return DoseRecord(
    id: 1,
    treatmentPlanId: 1,
    reminderTimeId: 1,
    medicineId: 'amlodipine_amlor',
    scientificNameAr: 'أملوديبين',
    scientificNameEn: 'Amlodipine',
    tradeNameAr: 'أملور',
    tradeNameEn: tradeNameEn,
    dose: '5 mg',
    imageFile: 'not_applicable',
    scheduledForUtc: DateTime.now().toUtc().add(scheduledOffset),
    status: DoseStatus.pending,
    snoozeCount: 0,
  );
}
