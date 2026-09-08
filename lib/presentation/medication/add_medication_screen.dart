import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../data/images/medicine_image_storage.dart';
import '../../data/repositories/manual_medication_repository.dart';
import '../../domain/models/manual_medication_schedule.dart';
import '../../domain/models/medicine_group.dart';
import '../../l10n/app_strings.dart';
import '../../notifications/medication_notification_scheduler.dart';
import '../widgets/medicine_image_editor.dart';
import '../widgets/treatment_schedule_fields.dart';

class AddMedicationScreen extends StatefulWidget {
  const AddMedicationScreen({
    required this.group,
    required this.repository,
    super.key,
  });

  final MedicineGroup group;
  final ManualMedicationRepository repository;

  @override
  State<AddMedicationScreen> createState() => _AddMedicationScreenState();
}

class _AddMedicationScreenState extends State<AddMedicationScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _doseController = TextEditingController();
  final MedicineImageStorage _imageStorage = MedicineImageStorage();

  late DateTime _startDate;
  late DateTime _endDate;
  final List<int> _reminderMinutes = <int>[8 * 60];
  bool _saving = false;
  bool _pickingImage = false;
  String? _temporaryImagePath;

  @override
  void initState() {
    super.initState();
    final DateTime now = DateTime.now();
    _startDate = DateTime(now.year, now.month, now.day);
    _endDate = _startDate.add(const Duration(days: 30));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _doseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Scaffold(
      appBar: AppBar(title: Text(strings.text('addMedication'))),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: <Widget>[
              _GroupHeader(group: widget.group),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.statusColors.warningContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.info_outline,
                      size: 20,
                      color: context.statusColors.onWarningContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        strings.text('manualMedicineWarning'),
                        style: TextStyle(
                          color: context.statusColors.onWarningContainer,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              MedicineImageEditor(
                imagePath: _temporaryImagePath,
                picking: _pickingImage,
                onPick: _pickImage,
                onRemove: () => setState(() => _temporaryImagePath = null),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: strings.text('medicineName'),
                  hintText: strings.text('medicineNameHint'),
                  prefixIcon: const Icon(Icons.medication_outlined),
                ),
                validator: _requiredText,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _doseController,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: strings.text('doseInstructions'),
                  hintText: strings.text('doseHint'),
                  prefixIcon: const Icon(Icons.science_outlined),
                ),
                validator: _requiredText,
              ),
              const SizedBox(height: 24),
              TreatmentDateRangeEditor(
                initialStartDate: _startDate,
                initialEndDate: _endDate,
                enabled: !_saving,
                onChanged: (DateTime startDate, DateTime endDate) {
                  _startDate = startDate;
                  _endDate = endDate;
                },
              ),
              const SizedBox(height: 24),
              ReminderTimesEditor(
                initialMinutes: _reminderMinutes,
                enabled: !_saving,
                onChanged: (List<int> minutes) {
                  _reminderMinutes
                    ..clear()
                    ..addAll(minutes);
                },
              ),
              const SizedBox(height: 32),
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
                      : strings.text('saveMedicine'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _requiredText(String? value) {
    if (value == null || value.trim().isEmpty) {
      return context.strings.text('requiredField');
    }
    return null;
  }

  Future<void> _pickImage() async {
    setState(() => _pickingImage = true);
    try {
      final String? path = await _imageStorage.pickTemporaryImage();
      if (path != null && mounted) {
        setState(() => _temporaryImagePath = path);
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.strings.text('medicineImageFailed'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _pickingImage = false);
      }
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() {
      _saving = true;
    });
    String? storedImagePath;
    bool scheduleCreated = false;
    try {
      final String? selectedImage = _temporaryImagePath;
      if (selectedImage != null) {
        storedImagePath = await _imageStorage.storeImage(
          sourcePath: selectedImage,
          storageKey: 'manual_medicine',
        );
      }
      final ManualMedicationScheduleDraft draft = ManualMedicationScheduleDraft(
        groupId: widget.group.id,
        medicineName: _nameController.text,
        dose: _doseController.text,
        startDate: _startDate,
        endDate: _endDate,
        reminderMinutes: _reminderMinutes,
        userImagePath: storedImagePath,
      );
      await widget.repository.createSchedule(draft);
      scheduleCreated = true;
      try {
        await MedicationNotificationScheduler.instance.synchronizeIfPermitted();
      } on Object {
        // The treatment is saved even if notification setup needs attention.
      }
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } on Object {
      if (!scheduleCreated) {
        await _imageStorage.deleteImage(storedImagePath);
      }
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.strings.text('saveMedicineFailed')),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.group});

  final MedicineGroup group;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.category_outlined),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(context.strings.text('medicineGroup')),
                const SizedBox(height: 2),
                Text(
                  Localizations.localeOf(context).languageCode == 'ar'
                      ? group.nameAr
                      : group.nameEn,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
