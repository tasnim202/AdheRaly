import 'package:flutter/material.dart';

import '../../data/repositories/treatment_repository.dart';
import '../../domain/models/medicine_catalog_item.dart';
import '../../domain/models/treatment_plan.dart';
import '../../l10n/app_strings.dart';
import '../../notifications/medication_notification_scheduler.dart';
import '../widgets/treatment_schedule_fields.dart';

class AddCatalogTreatmentScreen extends StatefulWidget {
  const AddCatalogTreatmentScreen({
    required this.medicine,
    required this.repository,
    super.key,
  });

  final MedicineCatalogItem medicine;
  final TreatmentRepository repository;

  @override
  State<AddCatalogTreatmentScreen> createState() =>
      _AddCatalogTreatmentScreenState();
}

class _AddCatalogTreatmentScreenState extends State<AddCatalogTreatmentScreen> {
  late DateTime _startDate;
  late DateTime _endDate;
  late MedicineStrength _selectedStrength;
  final List<int> _reminderMinutes = <int>[8 * 60];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final DateTime now = DateTime.now();
    _startDate = DateTime(now.year, now.month, now.day);
    _endDate = _startDate.add(const Duration(days: 30));
    _selectedStrength = widget.medicine.strengths.first;
  }

  @override
  Widget build(BuildContext context) {
    final MedicineCatalogItem medicine = widget.medicine;
    final AppStrings strings = context.strings;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Scaffold(
      appBar: AppBar(title: Text(strings.text('addToTreatments'))),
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
                      isArabic ? medicine.tradeNameAr : medicine.tradeNameEn,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isArabic
                          ? medicine.scientificNameAr
                          : medicine.scientificNameEn,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      strings.text('strengthWarning'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            DropdownButtonFormField<MedicineStrength>(
              initialValue: _selectedStrength,
              decoration: InputDecoration(
                labelText: strings.text('prescribedStrength'),
                prefixIcon: const Icon(Icons.science_outlined),
              ),
              items: medicine.strengths.map((MedicineStrength strength) {
                return DropdownMenuItem<MedicineStrength>(
                  value: strength,
                  child: Text(strength.value),
                );
              }).toList(growable: false),
              onChanged: (MedicineStrength? value) {
                if (value != null) {
                  setState(() {
                    _selectedStrength = value;
                  });
                }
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
                _saving ? strings.text('saving') : strings.text('saveSchedule'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
    });
    try {
      await widget.repository.create(
        TreatmentPlanDraft(
          medicineId: widget.medicine.id,
          medicineStrengthId: _selectedStrength.id,
          startDate: _startDate,
          endDate: _endDate,
          reminderMinutes: _reminderMinutes,
        ),
      );
      try {
        await MedicationNotificationScheduler.instance.synchronizeIfPermitted();
      } on Object {
        // The treatment is saved even if notification setup needs attention.
      }
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.strings.text('saveScheduleFailed')),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }
}
