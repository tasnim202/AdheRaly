import 'package:flutter/material.dart';

import '../../app/adhera_brand.dart';
import '../../app/app_settings_controller.dart';
import '../../data/repositories/profile_repository.dart';
import '../../domain/models/app_preferences.dart';
import '../../domain/models/patient_profile.dart';
import '../../l10n/app_strings.dart';
import '../../notifications/medication_notification_scheduler.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    required this.profileRepository,
    required this.onCompleted,
    this.requestNotificationPermission,
    super.key,
  });

  final ProfileRepository profileRepository;
  final Future<void> Function() onCompleted;
  final Future<void> Function()? requestNotificationPermission;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  final GlobalKey<FormState> _profileFormKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  PatientBloodType? _bloodType;
  int _pageIndex = 0;
  bool _finishing = false;

  static const int _pageCount = 4;

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Scaffold(
      body: AdheraBackground(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      strings.text(
                        'onboardingStep',
                        <String, String>{
                          'current': '${_pageIndex + 1}',
                          'total': '$_pageCount',
                        },
                      ),
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: (_pageIndex + 1) / _pageCount,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  onPageChanged: (int value) {
                    setState(() {
                      _pageIndex = value;
                    });
                  },
                  children: <Widget>[
                    _WelcomePage(
                      onLanguageSelected: (AppLanguage language) async {
                        final ScaffoldMessengerState messenger =
                            ScaffoldMessenger.of(context);
                        final String saveFailedMessage =
                            strings.text('settingsSaveFailed');
                        try {
                          await AppSettingsScope.of(context)
                              .setLanguage(language);
                        } on Object {
                          messenger.showSnackBar(
                            SnackBar(content: Text(saveFailedMessage)),
                          );
                        }
                      },
                    ),
                    const _SafetyPage(),
                    _ProfilePage(
                      formKey: _profileFormKey,
                      nameController: _nameController,
                      ageController: _ageController,
                      bloodType: _bloodType,
                      onBloodTypeChanged: (PatientBloodType? value) {
                        setState(() {
                          _bloodType = value;
                        });
                      },
                    ),
                    const _NotificationsPage(),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: _buildNavigation(strings),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavigation(AppStrings strings) {
    if (_pageIndex == _pageCount - 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          FilledButton.icon(
            onPressed:
                _finishing ? null : () => _finish(requestNotifications: true),
            icon: _finishing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.notifications_active_outlined),
            label: Text(
              strings.text(
                _finishing ? 'saving' : 'enableNotificationsAndStart',
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed:
                _finishing ? null : () => _finish(requestNotifications: false),
            child: Text(strings.text('continueWithoutNotifications')),
          ),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            onPressed: _finishing ? null : _goBack,
            icon: const Icon(Icons.arrow_back),
            label: Text(strings.text('back')),
          ),
        ],
      );
    }

    return Row(
      children: <Widget>[
        if (_pageIndex > 0) ...<Widget>[
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _goBack,
              icon: const Icon(Icons.arrow_back),
              label: Text(strings.text('back')),
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: FilledButton.icon(
            onPressed: _goNext,
            icon: const Icon(Icons.arrow_forward),
            label: Text(strings.text('next')),
          ),
        ),
      ],
    );
  }

  void _goNext() {
    if (_pageIndex == 2 &&
        !(_profileFormKey.currentState?.validate() ?? false)) {
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _goBack() {
    _pageController.previousPage(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _finish({required bool requestNotifications}) async {
    final String name = _nameController.text.trim();
    final int? age = int.tryParse(_ageController.text.trim());
    // The profile page can be disposed after PageView advances to step four,
    // so its FormState must not be used to validate the final action.
    if (name.isEmpty ||
        name.length > 100 ||
        age == null ||
        age < 1 ||
        age > 120) {
      _pageController.animateToPage(
        2,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
      return;
    }
    setState(() {
      _finishing = true;
    });
    try {
      await widget.profileRepository.save(
        PatientProfile.fromAge(
          displayName: name,
          age: age,
          bloodType: _bloodType,
        ),
      );
      if (requestNotifications) {
        try {
          final Future<void> Function()? requestPermission =
              widget.requestNotificationPermission;
          if (requestPermission != null) {
            await requestPermission();
          } else {
            await MedicationNotificationScheduler.instance
                .requestPermissionsAndSynchronize();
          }
        } on Object {
          // The user can enable notifications later from app settings.
        }
      }
      await widget.onCompleted();
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.strings.text('profileSaveFailed'))),
        );
        _pageController.animateToPage(
          2,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _finishing = false;
        });
      }
    }
  }
}

class _WelcomePage extends StatelessWidget {
  const _WelcomePage({required this.onLanguageSelected});

  final ValueChanged<AppLanguage> onLanguageSelected;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppSettingsController settings = AppSettingsScope.of(context);
    return _OnboardingPage(
      icon: Icons.medication_liquid_outlined,
      header: const Column(
        children: <Widget>[
          AdheraLogo(size: 170),
          SizedBox(height: 6),
          AdheraWordmark(),
        ],
      ),
      title: strings.text('onboardingWelcomeTitle'),
      body: strings.text('onboardingWelcomeBody'),
      children: <Widget>[
        const SizedBox(height: 26),
        Text(
          strings.text('chooseLanguage'),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 10),
        _LanguageOption(
          label: 'العربية',
          selected: settings.language == AppLanguage.arabic,
          onTap: () => onLanguageSelected(AppLanguage.arabic),
        ),
        const SizedBox(height: 10),
        _LanguageOption(
          label: 'English',
          selected: settings.language == AppLanguage.english,
          onTap: () => onLanguageSelected(AppLanguage.english),
        ),
      ],
    );
  }
}

class _SafetyPage extends StatelessWidget {
  const _SafetyPage();

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return _OnboardingPage(
      icon: Icons.health_and_safety_outlined,
      title: strings.text('onboardingSafetyTitle'),
      body: strings.text('onboardingSafetyBody'),
      children: <Widget>[
        const SizedBox(height: 22),
        _SafetyItem(
          icon: Icons.alarm_outlined,
          title: strings.text('reminderToolOnly'),
          body: strings.text('reminderToolOnlyBody'),
        ),
        _SafetyItem(
          icon: Icons.medical_services_outlined,
          title: strings.text('followPrescription'),
          body: strings.text('followPrescriptionBody'),
        ),
        _SafetyItem(
          icon: Icons.emergency_outlined,
          title: strings.text('medicalEmergency'),
          body: strings.text('medicalEmergencyBody'),
        ),
      ],
    );
  }
}

class _ProfilePage extends StatelessWidget {
  const _ProfilePage({
    required this.formKey,
    required this.nameController,
    required this.ageController,
    required this.bloodType,
    required this.onBloodTypeChanged,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final TextEditingController ageController;
  final PatientBloodType? bloodType;
  final ValueChanged<PatientBloodType?> onBloodTypeChanged;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Form(
      key: formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
        children: <Widget>[
          Icon(
            Icons.account_circle_outlined,
            size: 68,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 14),
          Text(
            strings.text('onboardingProfileTitle'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            strings.text('onboardingProfileBody'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 24),
          TextFormField(
            controller: nameController,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: strings.text('name'),
              hintText: strings.text('nameHint'),
              prefixIcon: const Icon(Icons.person_outline),
            ),
            validator: (String? value) {
              final String name = value?.trim() ?? '';
              if (name.isEmpty) {
                return strings.text('nameRequired');
              }
              if (name.length > 100) {
                return strings.text('nameTooLong');
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: ageController,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: strings.text('age'),
              hintText: strings.text('ageHint'),
              prefixIcon: const Icon(Icons.cake_outlined),
            ),
            validator: (String? value) {
              final int? age = int.tryParse((value ?? '').trim());
              if ((value ?? '').trim().isEmpty) {
                return strings.text('ageRequired');
              }
              if (age == null || age < 1 || age > 120) {
                return strings.text('ageInvalid');
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<PatientBloodType>(
            initialValue: bloodType,
            decoration: InputDecoration(
              labelText: strings.text('bloodType'),
              helperText: strings.text('bloodTypeOptional'),
              prefixIcon: const Icon(Icons.bloodtype_outlined),
            ),
            items: <DropdownMenuItem<PatientBloodType>>[
              DropdownMenuItem<PatientBloodType>(
                value: null,
                child: Text(strings.text('notSpecified')),
              ),
              ...PatientBloodType.values.map(
                (PatientBloodType value) => DropdownMenuItem<PatientBloodType>(
                  value: value,
                  child: Text(value.label),
                ),
              ),
            ],
            onChanged: onBloodTypeChanged,
          ),
        ],
      ),
    );
  }
}

class _NotificationsPage extends StatelessWidget {
  const _NotificationsPage();

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return _OnboardingPage(
      icon: Icons.notifications_active_outlined,
      title: strings.text('onboardingNotificationsTitle'),
      body: strings.text('onboardingNotificationsBody'),
      children: <Widget>[
        const SizedBox(height: 22),
        _SafetyItem(
          icon: Icons.lock_outline,
          title: strings.text('privateLockScreenReminder'),
          body: strings.text('privateLockScreenReminderBody'),
        ),
        _SafetyItem(
          icon: Icons.notifications_paused_outlined,
          title: strings.text('repeatReminder'),
          body: strings.text('repeatReminderBody'),
        ),
        const SizedBox(height: 8),
        Text(
          strings.text('notificationCanBeChangedLater'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({
    required this.icon,
    required this.title,
    required this.body,
    required this.children,
    this.header,
  });

  final IconData icon;
  final Widget? header;
  final String title;
  final String body;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
      children: <Widget>[
        header ??
            Icon(
              icon,
              size: 82,
              color: Theme.of(context).colorScheme.primary,
            ),
        const SizedBox(height: 20),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w900,
              ),
        ),
        const SizedBox(height: 12),
        Text(
          body,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.5),
        ),
        ...children,
      ],
    );
  }
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? Theme.of(context).colorScheme.primaryContainer
          : Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            border: Border.all(
              color: selected
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SafetyItem extends StatelessWidget {
  const _SafetyItem({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border:
              Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(body),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
