import 'package:app_settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_theme.dart';
import '../../app/app_support_config.dart';
import '../../l10n/app_strings.dart';
import '../../notifications/medication_notification_scheduler.dart';
import '../widgets/adheraly_page_route.dart';

class SettingsInfoScreen extends StatefulWidget {
  const SettingsInfoScreen({super.key});

  @override
  State<SettingsInfoScreen> createState() => _SettingsInfoScreenState();
}

class _SettingsInfoScreenState extends State<SettingsInfoScreen>
    with WidgetsBindingObserver {
  late Future<bool> _notificationStatus;
  bool _requestingNotifications = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _notificationStatus = _loadNotificationStatus();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshNotificationStatus();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<bool> _loadNotificationStatus() {
    return MedicationNotificationScheduler.instance.areRemindersReady();
  }

  void _refreshNotificationStatus() {
    if (!mounted) {
      return;
    }
    setState(() {
      _notificationStatus = _loadNotificationStatus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Scaffold(
      appBar: AppBar(title: Text(strings.text('settingsAndInformation'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
          children: <Widget>[
            _OfflinePrivacyCard(strings: strings),
            const SizedBox(height: 24),
            _SectionTitle(text: strings.text('notifications')),
            const SizedBox(height: 10),
            FutureBuilder<bool>(
              future: _notificationStatus,
              builder: (
                BuildContext context,
                AsyncSnapshot<bool> snapshot,
              ) {
                final bool? enabled = snapshot.data;
                final bool loading =
                    snapshot.connectionState != ConnectionState.done;
                final bool failed = snapshot.hasError;
                final String statusText = loading
                    ? strings.text('checkingNotificationStatus')
                    : failed
                        ? strings.text('notificationStatusUnavailable')
                        : enabled == true
                            ? strings.text('notificationStatusEnabled')
                            : strings.text('notificationStatusDisabled');
                return Card(
                  elevation: 0,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Icon(
                              enabled == true
                                  ? Icons.notifications_active_outlined
                                  : Icons.notifications_off_outlined,
                              color: enabled == true
                                  ? context.statusColors.success
                                  : Theme.of(context).colorScheme.error,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    strings.text('notificationPermission'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(statusText),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (enabled != true)
                          FilledButton.icon(
                            onPressed: loading || _requestingNotifications
                                ? null
                                : _requestNotificationPermission,
                            icon: _requestingNotifications
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.notifications_active_outlined,
                                  ),
                            label: Text(
                              strings.text('enableNotifications'),
                            ),
                          ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _openNotificationSettings,
                          icon: const Icon(Icons.open_in_new_outlined),
                          label: Text(
                            strings.text('openPhoneNotificationSettings'),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
            _SectionTitle(text: strings.text('informationAndSupport')),
            const SizedBox(height: 10),
            Card(
              elevation: 0,
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: <Widget>[
                  _InformationTile(
                    icon: Icons.health_and_safety_outlined,
                    title: strings.text('medicalDisclaimer'),
                    onTap: () => _openTextPage(
                      titleKey: 'medicalDisclaimer',
                      bodyKey: 'medicalDisclaimerBody',
                      icon: Icons.health_and_safety_outlined,
                    ),
                  ),
                  const Divider(height: 1),
                  _InformationTile(
                    icon: Icons.privacy_tip_outlined,
                    title: strings.text('privacyPolicy'),
                    onTap: () => _openTextPage(
                      titleKey: 'privacyPolicy',
                      bodyKey: 'privacyPolicyBody',
                      icon: Icons.privacy_tip_outlined,
                    ),
                  ),
                  const Divider(height: 1),
                  _InformationTile(
                    icon: Icons.menu_book_outlined,
                    title: strings.text('medicationSources'),
                    onTap: () => _openTextPage(
                      titleKey: 'medicationSources',
                      bodyKey: 'medicationSourcesBody',
                      icon: Icons.menu_book_outlined,
                    ),
                  ),
                  const Divider(height: 1),
                  _InformationTile(
                    icon: Icons.support_agent_outlined,
                    title: strings.text('contactSupport'),
                    subtitle: AppSupportConfig.supportEmail,
                    onTap: _openSupportEmail,
                  ),
                  const Divider(height: 1),
                  _InformationTile(
                    icon: Icons.info_outline,
                    title: strings.text('aboutApp'),
                    subtitle: strings.text(
                      'versionNumber',
                      <String, String>{
                        'version': AppSupportConfig.appVersion,
                        'build': AppSupportConfig.buildNumber,
                      },
                    ),
                    onTap: () => _openTextPage(
                      titleKey: 'aboutApp',
                      bodyKey: 'aboutAppBody',
                      icon: Icons.info_outline,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _requestNotificationPermission() async {
    setState(() {
      _requestingNotifications = true;
    });
    try {
      final bool allowed = await MedicationNotificationScheduler.instance
          .requestPermissionsAndSynchronize();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.strings.text(
              allowed ? 'notificationsEnabled' : 'notificationsDenied',
            ),
          ),
        ),
      );
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.strings.text('notificationsFailed')),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _requestingNotifications = false;
          _notificationStatus = _loadNotificationStatus();
        });
      }
    }
  }

  Future<void> _openNotificationSettings() async {
    try {
      await AppSettings.openAppSettings(type: AppSettingsType.notification);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.strings.text('openSettingsFailed')),
          ),
        );
      }
    }
  }

  Future<void> _openTextPage({
    required String titleKey,
    required String bodyKey,
    required IconData icon,
  }) async {
    await Navigator.of(context).push<void>(
      AdheralyPageRoute<void>(
        builder: (BuildContext context) => _InformationTextScreen(
          titleKey: titleKey,
          bodyKey: bodyKey,
          icon: icon,
        ),
      ),
    );
  }

  Future<void> _openSupportEmail() async {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: AppSupportConfig.supportEmail,
      query: _encodeQueryParameters(<String, String>{
        'subject': isArabic
            ? 'طلب دعم — تطبيق AdheRaly'
            : 'Support request — AdheRaly',
      }),
    );
    try {
      final bool opened = await launchUrl(
        emailUri,
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        _showEmailError();
      }
    } on Object {
      if (mounted) {
        _showEmailError();
      }
    }
  }

  String _encodeQueryParameters(Map<String, String> parameters) {
    return parameters.entries
        .map(
          (MapEntry<String, String> entry) =>
              '${Uri.encodeComponent(entry.key)}='
              '${Uri.encodeComponent(entry.value)}',
        )
        .join('&');
  }

  void _showEmailError() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.strings.text('emailAppUnavailable'))),
    );
  }
}

class _OfflinePrivacyCard extends StatelessWidget {
  const _OfflinePrivacyCard({required this.strings});

  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.phonelink_lock_outlined,
            color: Theme.of(context).colorScheme.onPrimaryContainer,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  strings.text('offlineAndPrivate'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 4),
                Text(strings.text('offlineAndPrivateBody')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
    );
  }
}

class _InformationTile extends StatelessWidget {
  const _InformationTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return ListTile(
      minVerticalPadding: 14,
      leading: Icon(icon),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: Icon(
        isArabic ? Icons.chevron_left : Icons.chevron_right,
      ),
      onTap: onTap,
    );
  }
}

class _InformationTextScreen extends StatelessWidget {
  const _InformationTextScreen({
    required this.titleKey,
    required this.bodyKey,
    required this.icon,
  });

  final String titleKey;
  final String bodyKey;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.strings.text(titleKey))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 36),
          children: <Widget>[
            Icon(
              icon,
              size: 58,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 18),
            Text(
              context.strings.text(bodyKey),
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    height: 1.65,
                  ),
            ),
            if (titleKey == 'privacyPolicy') ...<Widget>[
              const SizedBox(height: 22),
              FilledButton.tonalIcon(
                onPressed: () => _openPrivacyPolicy(context),
                icon: const Icon(Icons.open_in_new_rounded),
                label: Text(
                  context.strings.text('viewPrivacyPolicyOnline'),
                ),
              ),
            ],
            if (titleKey == 'aboutApp') ...<Widget>[
              const SizedBox(height: 20),
              Text(
                context.strings.text(
                  'versionNumber',
                  <String, String>{
                    'version': AppSupportConfig.appVersion,
                    'build': AppSupportConfig.buildNumber,
                  },
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _openPrivacyPolicy(BuildContext context) async {
    try {
      final bool opened = await launchUrl(
        Uri.parse(AppSupportConfig.privacyPolicyUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && context.mounted) {
        _showPrivacyPolicyError(context);
      }
    } on Object {
      if (context.mounted) {
        _showPrivacyPolicyError(context);
      }
    }
  }

  void _showPrivacyPolicyError(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.strings.text('openPrivacyPolicyFailed')),
      ),
    );
  }
}
