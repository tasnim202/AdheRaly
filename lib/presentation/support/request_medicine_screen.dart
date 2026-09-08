import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_support_config.dart';
import '../../app/app_theme.dart';
import '../../domain/models/medicine_group.dart';
import '../../l10n/app_strings.dart';

class RequestMedicineScreen extends StatefulWidget {
  const RequestMedicineScreen({required this.group, super.key});

  final MedicineGroup group;

  @override
  State<RequestMedicineScreen> createState() => _RequestMedicineScreenState();
}

class _RequestMedicineScreenState extends State<RequestMedicineScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _strengthController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  bool _openingEmail = false;

  @override
  void dispose() {
    _nameController.dispose();
    _strengthController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final AppStrings strings = context.strings;
    final String groupName =
        isArabic ? widget.group.nameAr : widget.group.nameEn;
    return Scaffold(
      appBar: AppBar(title: Text(strings.text('requestMedicine'))),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
            children: <Widget>[
              Text(
                strings.text('requestMedicineIntro'),
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      height: 1.5,
                    ),
              ),
              const SizedBox(height: 18),
              InputDecorator(
                decoration: InputDecoration(
                  labelText: strings.text('medicineGroup'),
                  prefixIcon: const Icon(Icons.category_outlined),
                ),
                child: Text(
                  groupName,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: strings.text('missingMedicineName'),
                  hintText: strings.text('missingMedicineNameHint'),
                  prefixIcon: const Icon(Icons.medication_outlined),
                ),
                validator: (String? value) {
                  if (value == null || value.trim().isEmpty) {
                    return strings.text('requiredField');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _strengthController,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: strings.text('strengthOptional'),
                  hintText: strings.text('strengthOptionalHint'),
                  prefixIcon: const Icon(Icons.science_outlined),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _notesController,
                minLines: 3,
                maxLines: 5,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  labelText: strings.text('notesOptional'),
                  hintText: strings.text('notesOptionalHint'),
                  alignLabelWithHint: true,
                  prefixIcon: const Icon(Icons.notes_outlined),
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.statusColors.warningContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.privacy_tip_outlined,
                      color: context.statusColors.onWarningContainer,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        strings.text('emailPrivacyWarning'),
                        style: TextStyle(
                          color: context.statusColors.onWarningContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                '${strings.text('supportEmail')}: '
                '${AppSupportConfig.supportEmail}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _openingEmail ? null : _openEmailApp,
                icon: _openingEmail
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.outgoing_mail),
                label: Text(
                  strings.text(
                    _openingEmail ? 'openingEmailApp' : 'openEmailApp',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openEmailApp() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() {
      _openingEmail = true;
    });
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final String groupName =
        isArabic ? widget.group.nameAr : widget.group.nameEn;
    final String medicineName = _nameController.text.trim();
    final String strength = _strengthController.text.trim();
    final String notes = _notesController.text.trim();
    final String subject = isArabic
        ? 'طلب إضافة دواء: $medicineName'
        : 'Medication addition request: $medicineName';
    final String body = isArabic
        ? _arabicBody(groupName, medicineName, strength, notes)
        : _englishBody(groupName, medicineName, strength, notes);
    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: AppSupportConfig.supportEmail,
      query: _encodeQueryParameters(<String, String>{
        'subject': subject,
        'body': body,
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
    } finally {
      if (mounted) {
        setState(() {
          _openingEmail = false;
        });
      }
    }
  }

  String _arabicBody(
    String groupName,
    String medicineName,
    String strength,
    String notes,
  ) {
    return 'طلب إضافة دواء إلى تطبيق AdheRaly\n\n'
        'المجموعة: $groupName\n'
        'اسم الدواء: $medicineName\n'
        'التركيز: ${strength.isEmpty ? 'غير محدد' : strength}\n'
        'ملاحظات: ${notes.isEmpty ? 'لا توجد' : notes}\n\n'
        'هذا الطلب لا يحتوي على معلومات صحية شخصية.';
  }

  String _englishBody(
    String groupName,
    String medicineName,
    String strength,
    String notes,
  ) {
    return 'Medication addition request for AdheRaly\n\n'
        'Group: $groupName\n'
        'Medication name: $medicineName\n'
        'Strength: ${strength.isEmpty ? 'Not specified' : strength}\n'
        'Notes: ${notes.isEmpty ? 'None' : notes}\n\n'
        'This request does not contain personal health information.';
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
