import 'package:flutter/material.dart';

import '../../app/adhera_brand.dart';
import '../../app/app_settings_controller.dart';
import '../../data/database/app_database.dart';
import '../../data/images/medicine_image_storage.dart';
import '../../data/repositories/profile_repository.dart';
import '../../domain/models/app_preferences.dart';
import '../../domain/models/patient_profile.dart';
import '../../l10n/app_strings.dart';
import '../../notifications/medication_notification_scheduler.dart';
import '../settings/settings_info_screen.dart';
import '../widgets/adheraly_page_route.dart';

class ProfileSettingsScreen extends StatefulWidget {
  const ProfileSettingsScreen({
    required this.repository,
    required this.onProfileChanged,
    this.initialProfile,
    this.isInitialSetup = false,
    super.key,
  });

  final ProfileRepository repository;
  final PatientProfile? initialProfile;
  final bool isInitialSetup;
  final Future<void> Function() onProfileChanged;

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _ageController;
  late PatientBloodType? _bloodType;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final PatientProfile? profile = widget.initialProfile;
    _nameController = TextEditingController(text: profile?.displayName ?? '');
    _ageController = TextEditingController(
      text: profile == null ? '' : profile.ageOn(DateTime.now()).toString(),
    );
    _bloodType = profile?.bloodType;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppSettingsController settings = AppSettingsScope.of(context);
    return Scaffold(
      appBar: widget.isInitialSetup
          ? null
          : AppBar(title: Text(strings.text('profileTitle'))),
      body: AdheraBackground(
        child: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 36),
              children: <Widget>[
                _ProfileHero(
                  title: widget.isInitialSetup
                      ? strings.text('profileSetupTitle')
                      : strings.text('profileTitle'),
                  subtitle: strings.text('profileIntro'),
                ),
                const SizedBox(height: 28),
                TextFormField(
                  controller: _nameController,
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
                  controller: _ageController,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: strings.text('age'),
                    hintText: strings.text('ageHint'),
                    prefixIcon: const Icon(Icons.cake_outlined),
                  ),
                  validator: (String? value) {
                    if ((value ?? '').trim().isEmpty) {
                      return strings.text('ageRequired');
                    }
                    final int? age = int.tryParse(value!.trim());
                    if (age == null || age < 1 || age > 120) {
                      return strings.text('ageInvalid');
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                _ChoiceSection(
                  icon: Icons.bloodtype_outlined,
                  label: strings.text('bloodType'),
                  helperText: strings.text('bloodTypeOptional'),
                  choices: <Widget>[
                    ChoiceChip(
                      key: const ValueKey<String>('blood-type-not-specified'),
                      label: Text(strings.text('notSpecified')),
                      selected: _bloodType == null,
                      onSelected: (bool selected) {
                        if (selected) {
                          setState(() => _bloodType = null);
                        }
                      },
                    ),
                    ...PatientBloodType.values.map(
                      (PatientBloodType bloodType) => ChoiceChip(
                        key: ValueKey<PatientBloodType>(bloodType),
                        label: Text(bloodType.label),
                        selected: _bloodType == bloodType,
                        onSelected: (bool selected) {
                          if (selected) {
                            setState(() => _bloodType = bloodType);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Text(
                  strings.text('preferences'),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 14),
                _ChoiceSection(
                  key: ValueKey<AppLanguage>(settings.language),
                  icon: Icons.language_outlined,
                  label: strings.text('language'),
                  choices: AppLanguage.values.map((AppLanguage language) {
                    return ChoiceChip(
                      key: ValueKey<String>('language-choice-${language.code}'),
                      label: Text(
                        language == AppLanguage.arabic
                            ? strings.text('arabic')
                            : strings.text('english'),
                      ),
                      selected: settings.language == language,
                      onSelected: (bool selected) async {
                        if (selected) {
                          await _savePreference(
                            () => settings.setLanguage(language),
                          );
                        }
                      },
                    );
                  }).toList(growable: false),
                ),
                const SizedBox(height: 16),
                _ChoiceSection(
                  key: ValueKey<AppFontSize>(settings.fontSize),
                  icon: Icons.format_size_outlined,
                  label: strings.text('fontSize'),
                  choices: AppFontSize.values.map((AppFontSize fontSize) {
                    return ChoiceChip(
                      key:
                          ValueKey<String>('font-size-choice-${fontSize.name}'),
                      label: Text(strings.text(_fontSizeKey(fontSize))),
                      selected: settings.fontSize == fontSize,
                      onSelected: (bool selected) async {
                        if (selected) {
                          await _savePreference(
                            () => settings.setFontSize(fontSize),
                          );
                        }
                      },
                    );
                  }).toList(growable: false),
                ),
                const SizedBox(height: 16),
                _ChoiceSection(
                  key: ValueKey<AppThemePreference>(settings.themePreference),
                  icon: Icons.contrast_outlined,
                  label: strings.text('themeMode'),
                  helperText: strings.text('appearance'),
                  choices: AppThemePreference.values.map(
                    (AppThemePreference preference) {
                      return ChoiceChip(
                        key: ValueKey<String>(
                          'theme-choice-${preference.name}',
                        ),
                        label: Text(
                          strings.text(_themePreferenceKey(preference)),
                        ),
                        selected: settings.themePreference == preference,
                        onSelected: (bool selected) async {
                          if (selected) {
                            await _savePreference(
                              () => settings.setThemePreference(preference),
                            );
                          }
                        },
                      );
                    },
                  ).toList(growable: false),
                ),
                const SizedBox(height: 28),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(
                    _saving
                        ? strings.text('saving')
                        : strings.text('saveProfile'),
                  ),
                ),
                if (!widget.isInitialSetup) ...<Widget>[
                  const SizedBox(height: 28),
                  const Divider(),
                  const SizedBox(height: 12),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    elevation: 0,
                    child: ListTile(
                      minVerticalPadding: 16,
                      leading: const Icon(Icons.settings_outlined),
                      title: Text(
                        strings.text('appSettingsAndInformation'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        strings.text('appSettingsAndInformationSubtitle'),
                      ),
                      trailing: Icon(
                        Localizations.localeOf(context).languageCode == 'ar'
                            ? Icons.chevron_left
                            : Icons.chevron_right,
                      ),
                      onTap: _openSettingsAndInformation,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Divider(),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _deleteAllData,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                    icon: const Icon(Icons.delete_forever_outlined),
                    label: Text(strings.text('deleteAllData')),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openSettingsAndInformation() async {
    await Navigator.of(context).push<void>(
      AdheralyPageRoute<void>(
        builder: (BuildContext context) => const SettingsInfoScreen(),
      ),
    );
  }

  Future<void> _savePreference(Future<void> Function() save) async {
    try {
      await save();
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.strings.text('settingsSaveFailed'))),
        );
      }
    }
  }

  String _fontSizeKey(AppFontSize size) {
    return switch (size) {
      AppFontSize.small => 'fontSmall',
      AppFontSize.medium => 'fontMedium',
      AppFontSize.large => 'fontLarge',
      AppFontSize.extraLarge => 'fontExtraLarge',
    };
  }

  String _themePreferenceKey(AppThemePreference preference) {
    return switch (preference) {
      AppThemePreference.system => 'themeSystem',
      AppThemePreference.light => 'themeLight',
      AppThemePreference.dark => 'themeDark',
    };
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.repository.save(
        PatientProfile.fromAge(
          displayName: _nameController.text.trim(),
          age: int.parse(_ageController.text.trim()),
          bloodType: _bloodType,
        ),
      );
      await widget.onProfileChanged();
      if (!mounted) {
        return;
      }
      if (widget.isInitialSetup) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.strings.text('profileSaved'))),
      );
      Navigator.of(context).pop();
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.strings.text('profileSaveFailed'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _deleteAllData() async {
    final AppStrings strings = context.strings;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(strings.text('deleteDataTitle')),
        content: Text(strings.text('deleteDataBody')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(strings.text('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(strings.text('delete')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    setState(() => _saving = true);
    try {
      await MedicationNotificationScheduler.instance.cancelAll();
      await AppDatabase.instance.clearAllUserData();
      await MedicineImageStorage().deleteAllImages();
      await widget.onProfileChanged();
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } on Object {
      try {
        await MedicationNotificationScheduler.instance.synchronizeIfPermitted();
      } on Object {
        // The next app resume can retry notification synchronization.
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.strings.text('deleteDataFailed'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }
}

class _ProfileHero extends StatelessWidget {
  const _ProfileHero({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.primaryContainer.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.primary.withValues(alpha: 0.18)),
      ),
      child: Column(
        children: <Widget>[
          const AdheraLogo(size: 76),
          const SizedBox(height: 10),
          Text(
            AdheraBrand.name,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}

class _ChoiceSection extends StatelessWidget {
  const _ChoiceSection({
    required this.icon,
    required this.label,
    required this.choices,
    this.helperText,
    super.key,
  });

  final IconData icon;
  final String label;
  final String? helperText;
  final List<Widget> choices;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                ExcludeSemantics(
                  child: Icon(icon, color: colors.primary),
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
            if (helperText != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                helperText!,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: choices,
            ),
          ],
        ),
      ),
    );
  }
}
