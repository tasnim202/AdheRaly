import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../data/repositories/profile_repository.dart';
import '../domain/models/patient_profile.dart';
import '../l10n/app_strings.dart';
import '../notifications/medication_notification_scheduler.dart';
import '../presentation/navigation/main_navigation_shell.dart';
import '../presentation/onboarding/onboarding_screen.dart';
import 'app_bootstrap.dart';
import 'adhera_brand.dart';
import 'app_settings_controller.dart';
import 'app_theme.dart';

class HypertensionReminderApp extends StatefulWidget {
  const HypertensionReminderApp({super.key});

  @override
  State<HypertensionReminderApp> createState() =>
      _HypertensionReminderAppState();
}

class _HypertensionReminderAppState extends State<HypertensionReminderApp>
    with WidgetsBindingObserver {
  final AppSettingsController _settings = AppSettingsController();
  final ProfileRepository _profileRepository = ProfileRepository();
  late Future<PatientProfile?> _initialization;
  bool _appReady = false;
  bool _resynchronizingNotifications = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initialization = _initialize();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _resynchronizeNotifications();
    }
  }

  Future<void> _resynchronizeNotifications() async {
    if (!_appReady || _resynchronizingNotifications) {
      return;
    }
    _resynchronizingNotifications = true;
    try {
      await MedicationNotificationScheduler.instance.synchronizeIfPermitted();
    } on Object {
      // A later resume can retry without interrupting the visible app.
    } finally {
      _resynchronizingNotifications = false;
    }
  }

  Future<PatientProfile?> _initialize() async {
    _appReady = false;
    await AppBootstrap().initialize();
    await _settings.load();
    final PatientProfile? profile = await _profileRepository.getProfile();
    _appReady = true;
    return profile;
  }

  Future<void> _reloadProfile() async {
    setState(() {
      _initialization = _profileRepository.getProfile();
    });
    await _initialization;
  }

  void _retry() {
    setState(() {
      _initialization = _initialize();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppSettingsScope(
      controller: _settings,
      child: AnimatedBuilder(
        animation: _settings,
        builder: (BuildContext context, Widget? child) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: AdheraBrand.name,
            locale: _settings.locale,
            supportedLocales: const <Locale>[
              Locale('ar'),
              Locale('en'),
            ],
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: buildLightAppTheme(),
            darkTheme: buildDarkAppTheme(),
            themeMode: _settings.themeMode,
            builder: (BuildContext context, Widget? child) {
              final MediaQueryData media = MediaQuery.of(context);
              final double systemScale = media.textScaler.scale(16) / 16;
              return MediaQuery(
                data: media.copyWith(
                  textScaler: TextScaler.linear(
                    systemScale * _settings.fontSize.scale,
                  ),
                ),
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: FutureBuilder<PatientProfile?>(
              future: _initialization,
              builder: (
                BuildContext context,
                AsyncSnapshot<PatientProfile?> snapshot,
              ) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const _LoadingScreen();
                }
                if (snapshot.hasError) {
                  return _StartupErrorScreen(onRetry: _retry);
                }
                final PatientProfile? profile = snapshot.data;
                if (profile == null) {
                  return OnboardingScreen(
                    profileRepository: _profileRepository,
                    onCompleted: _reloadProfile,
                  );
                }
                return MainNavigationShell(
                  key: ValueKey<String>(
                    '${profile.displayName}|${profile.dateOfBirth.toIso8601String()}|'
                    '${profile.bloodType?.name}',
                  ),
                  profile: profile,
                  profileRepository: _profileRepository,
                  onProfileChanged: _reloadProfile,
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AdheraBackground(
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const AdheraLogo(size: 150),
                const SizedBox(height: 8),
                Text(
                  AdheraBrand.name,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 24),
                const SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(strokeWidth: 3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StartupErrorScreen extends StatelessWidget {
  const _StartupErrorScreen({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(Icons.error_outline, size: 52),
                const SizedBox(height: 16),
                Text(
                  strings.text('databaseError'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: Text(strings.text('tryAgain')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
