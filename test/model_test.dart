import 'package:flutter_test/flutter_test.dart';
import 'package:hypertension_reminder/domain/models/dose_record.dart';
import 'package:hypertension_reminder/domain/models/app_preferences.dart';
import 'package:hypertension_reminder/domain/models/manual_medication_schedule.dart';
import 'package:hypertension_reminder/domain/models/medicine_catalog_item.dart';
import 'package:hypertension_reminder/domain/models/medicine_group.dart';
import 'package:hypertension_reminder/domain/models/patient_profile.dart';
import 'package:hypertension_reminder/domain/models/treatment_summary.dart';

void main() {
  test('theme preference safely falls back to the phone setting', () {
    expect(
      AppThemePreference.fromCode('dark'),
      AppThemePreference.dark,
    );
    expect(
      AppThemePreference.fromCode('unsupported'),
      AppThemePreference.system,
    );
  });

  test('medicine group is read from a database row', () {
    final MedicineGroup group = MedicineGroup.fromMap(<String, Object?>{
      'group_id': 'antihypertensives',
      'name_ar': 'أدوية الضغط',
      'name_en': 'Antihypertensive medicines',
      'sort_order': 1,
    });

    expect(group.id, 'antihypertensives');
    expect(group.nameAr, 'أدوية الضغط');
  });

  test('manual schedule sorts and removes duplicate reminder times', () {
    final ManualMedicationScheduleDraft draft = ManualMedicationScheduleDraft(
      groupId: 'other_user_medicines',
      medicineName: 'Test medicine',
      dose: '5 mg',
      startDate: DateTime(2026, 8, 18),
      endDate: DateTime(2026, 9, 18),
      reminderMinutes: <int>[20 * 60, 8 * 60, 8 * 60],
      userImagePath: '/private/manual.jpg',
    );

    expect(draft.reminderMinutes, <int>[8 * 60, 20 * 60]);
    expect(draft.startDateSql, '2026-08-18');
    expect(draft.endDateSql, '2026-09-18');
    expect(draft.userImagePath, '/private/manual.jpg');
  });

  test('catalog item reads names, strength, and draft status', () {
    const MedicineCatalogItem medicine = MedicineCatalogItem(
      id: 'amlodipine_amlor',
      scientificNameAr: 'أملوديبين',
      scientificNameEn: 'Amlodipine',
      tradeNameAr: 'أملور',
      tradeNameEn: 'Amlor',
      descriptionAr: 'وصف تجريبي.',
      descriptionEn: 'Draft description.',
      imageFile: 'pending/amlodipine_amlor.webp',
      reviewStatus: 'draft',
      strengths: <MedicineStrength>[
        MedicineStrength(
          id: 'amlodipine_amlor_5_mg',
          value: '5 mg',
          sortOrder: 1,
        ),
        MedicineStrength(
          id: 'amlodipine_amlor_10_mg',
          value: '10 mg',
          sortOrder: 2,
        ),
      ],
    );

    expect(medicine.strengths.length, 2);
    expect(medicine.strengths.first.value, '5 mg');
    expect(medicine.isApproved, isFalse);
    expect(medicine.hasReadyImage, isFalse);
    expect(medicine.hasUserImage, isFalse);

    final MedicineCatalogItem withUserImage = medicine.copyWith(
      userImagePath: '/private/amlodipine.jpg',
    );
    expect(withUserImage.hasUserImage, isTrue);
    expect(withUserImage.hasReadyImage, isFalse);
    expect(withUserImage.copyWith(clearUserImage: true).hasUserImage, isFalse);
  });

  test('treatment summary reads joined database values', () {
    final TreatmentSummary treatment = TreatmentSummary.fromMap(
      <String, Object?>{
        'treatment_plan_id': 7,
        'medicine_id': 'user_test',
        'medicine_strength_id': null,
        'entry_type': 'user',
        'medicine_name_ar': 'دواء تجريبي',
        'medicine_name_en': 'Test medicine',
        'scientific_name_ar': 'دواء تجريبي',
        'scientific_name_en': 'Test medicine',
        'dose': '5 mg',
        'group_name_ar': 'أدوية الضغط',
        'group_name_en': 'Antihypertensives',
        'start_date': '2026-08-18',
        'end_date': '2026-09-18',
        'status': 'active',
        'image_file': 'not_applicable',
        'user_image_path': '/private/manual.jpg',
      },
      <int>[480, 1200],
    );

    expect(treatment.id, 7);
    expect(treatment.isActive, isTrue);
    expect(treatment.isUserMedicine, isTrue);
    expect(treatment.reminderMinutes, <int>[480, 1200]);
    expect(treatment.userImagePath, '/private/manual.jpg');
  });

  test('patient profile calculates age from the locally stored birth date', () {
    final PatientProfile profile = PatientProfile.fromAge(
      displayName: 'Tasnim',
      age: 23,
      bloodType: PatientBloodType.oPositive,
    );

    expect(profile.displayName, 'Tasnim');
    expect(profile.ageOn(DateTime.now()), 23);
    expect(profile.bloodType?.label, 'O+');
  });

  test('patient profile reads an optional blood type from the database', () {
    final PatientProfile profile = PatientProfile.fromMap(<String, Object?>{
      'display_name': 'Test patient',
      'date_of_birth': '2000-01-01',
      'gender': null,
      'blood_type': 'AB-',
    });

    expect(profile.bloodType, PatientBloodType.abNegative);
  });

  test('dose record reads status, dose, and local schedule', () {
    final DoseRecord dose = DoseRecord.fromMap(<String, Object?>{
      'dose_event_id': 3,
      'treatment_plan_id': 7,
      'reminder_time_id': 9,
      'medicine_id': 'user_test',
      'scientific_name_ar': 'دواء تجريبي',
      'scientific_name_en': 'Test medicine',
      'trade_name_ar': 'دواء تجريبي',
      'trade_name_en': 'Test medicine',
      'dose': '5 mg',
      'image_file': 'not_applicable',
      'user_image_path': '/private/dose.jpg',
      'scheduled_for_utc_ms': 1_700_000_000_000,
      'status': 'pending',
      'snooze_count': 1,
      'last_snoozed_at_utc_ms': 1_700_000_120_000,
      'snoozed_until_utc_ms': 1_700_000_420_000,
    });

    expect(dose.id, 3);
    expect(dose.status, DoseStatus.pending);
    expect(dose.dose, '5 mg');
    expect(dose.scheduledForUtc.isUtc, isTrue);
    expect(dose.snoozeCount, 1);
    expect(dose.lastSnoozedAtUtc?.isUtc, isTrue);
    expect(
      dose.snoozedUntilUtc?.millisecondsSinceEpoch,
      1_700_000_420_000,
    );
    expect(
      dose.effectiveDueUtc.millisecondsSinceEpoch,
      1_700_000_420_000,
    );
    expect(dose.effectiveDueUtc.isUtc, isTrue);
    expect(dose.hasReadyImage, isFalse);
    expect(dose.hasUserImage, isTrue);
  });
}
