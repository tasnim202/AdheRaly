import 'package:flutter/material.dart';

import '../../data/images/medicine_image_storage.dart';
import '../../data/repositories/treatment_repository.dart';
import '../../domain/models/medicine_catalog_item.dart';
import '../../domain/models/treatment_plan.dart';
import '../../domain/models/treatment_summary.dart';
import '../../l10n/app_strings.dart';
import '../../notifications/medication_notification_scheduler.dart';
import '../widgets/medicine_image_editor.dart';
import '../widgets/treatment_schedule_fields.dart';

class EditTreatmentScreen extends StatefulWidget {
  const EditTreatmentScreen({
    required this.treatment,
    required this.repository,
    super.key,
  });

  final TreatmentSummary treatment;
  final TreatmentRepository repository;

  @override
  State<EditTreatmentScreen> createState() => _EditTreatmentScreenState();
}

class _EditTreatmentScreenState extends State<EditTreatmentScreen> {
  late DateTime _startDate;
  late DateTime _endDate;
  late List<int> _reminderMinutes;
  late final TextEditingController _manualDoseController;
  final MedicineImageStorage _imageStorage = MedicineImageStorage();
  Future<List<MedicineStrength>>? _strengths;
  String? _selectedStrengthId;
  bool _saving = false;
  bool _pickingImage = false;
  bool _removeExistingImage = false;
  String? _temporaryImagePath;

  bool get _hasReadyAssetImage =>
      widget.treatment.imageFile != 'not_applicable' &&
      !widget.treatment.imageFile.startsWith('pending/');

  String? get _previewImagePath {
    if (_temporaryImagePath != null) {
      return _temporaryImagePath;
    }
    if (_removeExistingImage) {
      return null;
    }
    return widget.treatment.userImagePath;
  }

  @override
  void initState() {
    super.initState();
    _startDate = widget.treatment.startDate;
    _endDate = widget.treatment.endDate;
    _reminderMinutes = List<int>.from(widget.treatment.reminderMinutes);
    _manualDoseController = TextEditingController(text: widget.treatment.dose);
    _selectedStrengthId = widget.treatment.medicineStrengthId;
    if (!widget.treatment.isUserMedicine) {
      _strengths = widget.repository.listStrengths(
        widget.treatment.medicineId,
      );
    }
  }

  @override
  void dispose() {
    _manualDoseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Scaffold(
      appBar: AppBar(title: Text(strings.text('editTreatment'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: <Widget>[
            Card(
              elevation: 0,
              color: Theme.of(context).colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isArabic
                          ? widget.treatment.medicineNameAr
                          : widget.treatment.medicineNameEn,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${isArabic ? widget.treatment.groupNameAr : widget.treatment.groupNameEn} • '
                      '${widget.treatment.dose}',
                    ),
                  ],
                ),
              ),
            ),
            if (!_hasReadyAssetImage) ...<Widget>[
              const SizedBox(height: 20),
              MedicineImageEditor(
                imagePath: _previewImagePath,
                picking: _pickingImage,
                onPick: _pickImage,
                onRemove: () {
                  setState(() {
                    _temporaryImagePath = null;
                    _removeExistingImage = true;
                  });
                },
              ),
            ],
            const SizedBox(height: 24),
            if (widget.treatment.isUserMedicine)
              TextField(
                controller: _manualDoseController,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: strings.text('doseInstructions'),
                  prefixIcon: const Icon(Icons.science_outlined),
                ),
              )
            else
              FutureBuilder<List<MedicineStrength>>(
                future: _strengths,
                builder: (
                  BuildContext context,
                  AsyncSnapshot<List<MedicineStrength>> snapshot,
                ) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const LinearProgressIndicator();
                  }
                  final List<MedicineStrength> strengths =
                      snapshot.data ?? <MedicineStrength>[];
                  return DropdownButtonFormField<String>(
                    initialValue: strengths.any(
                      (MedicineStrength item) => item.id == _selectedStrengthId,
                    )
                        ? _selectedStrengthId
                        : null,
                    decoration: InputDecoration(
                      labelText: strings.text('prescribedStrength'),
                      prefixIcon: const Icon(Icons.science_outlined),
                    ),
                    items: strengths.map((MedicineStrength strength) {
                      return DropdownMenuItem<String>(
                        value: strength.id,
                        child: Text(strength.value),
                      );
                    }).toList(growable: false),
                    onChanged: (String? value) {
                      setState(() {
                        _selectedStrengthId = value;
                      });
                    },
                  );
                },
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
                _saving ? strings.text('saving') : strings.text('saveChanges'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickImage() async {
    setState(() => _pickingImage = true);
    try {
      final String? path = await _imageStorage.pickTemporaryImage();
      if (path != null && mounted) {
        setState(() {
          _temporaryImagePath = path;
          _removeExistingImage = false;
        });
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
    if (widget.treatment.isUserMedicine &&
        _manualDoseController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.strings.text('requiredField'))),
      );
      return;
    }
    if (!widget.treatment.isUserMedicine && _selectedStrengthId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.strings.text('selectStrengthRequired')),
        ),
      );
      return;
    }
    setState(() {
      _saving = true;
    });
    try {
      final TreatmentPlanDraft draft = TreatmentPlanDraft(
        medicineId: widget.treatment.medicineId,
        medicineStrengthId: _selectedStrengthId,
        startDate: _startDate,
        endDate: _endDate,
        reminderMinutes: _reminderMinutes,
      );
      await widget.repository.update(
        widget.treatment.id,
        draft,
        manualDose:
            widget.treatment.isUserMedicine ? _manualDoseController.text : null,
      );
      final String? temporaryImagePath = _temporaryImagePath;
      if (temporaryImagePath != null) {
        final String storedImagePath = await _imageStorage.storeImage(
          sourcePath: temporaryImagePath,
          storageKey: widget.treatment.medicineId,
        );
        try {
          await widget.repository.setMedicineUserImagePath(
            widget.treatment.medicineId,
            storedImagePath,
          );
        } on Object {
          await _imageStorage.deleteImage(storedImagePath);
          rethrow;
        }
        await _imageStorage.deleteImage(widget.treatment.userImagePath);
      } else if (_removeExistingImage &&
          widget.treatment.userImagePath != null) {
        await widget.repository.setMedicineUserImagePath(
          widget.treatment.medicineId,
          null,
        );
        await _imageStorage.deleteImage(widget.treatment.userImagePath);
      }
      try {
        await MedicationNotificationScheduler.instance.synchronizeIfPermitted();
      } on Object {
        // The edit remains saved; notifications can resync on the next launch.
      }
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } on Object {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.strings.text('saveChangesFailed')),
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
