import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hypertension_reminder/app/app_settings_controller.dart';
import 'package:hypertension_reminder/app/app_theme.dart';
import 'package:hypertension_reminder/data/repositories/profile_repository.dart';
import 'package:hypertension_reminder/domain/models/app_preferences.dart';
import 'package:hypertension_reminder/domain/models/patient_profile.dart';
import 'package:hypertension_reminder/presentation/onboarding/onboarding_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'step four completes after the profile page is left',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final _MemoryProfileRepository repository = _MemoryProfileRepository();
      final AppSettingsController settings = AppSettingsController(
        initialPreferences: const AppPreferences.defaults(),
      );
      addTearDown(settings.dispose);
      bool permissionRequested = false;
      bool completed = false;

      await tester.pumpWidget(
        AppSettingsScope(
          controller: settings,
          child: MaterialApp(
            locale: const Locale('ar'),
            supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: buildAppTheme(),
            home: OnboardingScreen(
              profileRepository: repository,
              requestNotificationPermission: () async {
                permissionRequested = true;
              },
              onCompleted: () async {
                completed = true;
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();

      final Finder fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'تسنيم');
      await tester.enterText(fields.at(1), '23');
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();

      expect(find.text('الخطوة 4 من 4'), findsOneWidget);
      await tester.tap(find.text('تفعيل الإشعارات وبدء الاستخدام'));
      await tester.pumpAndSettle();

      expect(repository.savedProfile?.displayName, 'تسنيم');
      expect(permissionRequested, isTrue);
      expect(completed, isTrue);
      expect(find.text('الخطوة 3 من 4'), findsNothing);
    },
  );
}

class _MemoryProfileRepository extends ProfileRepository {
  PatientProfile? savedProfile;

  @override
  Future<void> save(PatientProfile profile) async {
    savedProfile = profile;
  }
}
