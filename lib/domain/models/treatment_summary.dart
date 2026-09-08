class TreatmentSummary {
  const TreatmentSummary({
    required this.id,
    required this.medicineId,
    required this.medicineStrengthId,
    required this.entryType,
    required this.medicineNameAr,
    required this.medicineNameEn,
    required this.scientificNameAr,
    required this.scientificNameEn,
    required this.dose,
    required this.groupNameAr,
    required this.groupNameEn,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.reminderMinutes,
    this.imageFile = 'not_applicable',
    this.userImagePath,
  });

  final int id;
  final String medicineId;
  final String? medicineStrengthId;
  final String entryType;
  final String medicineNameAr;
  final String medicineNameEn;
  final String scientificNameAr;
  final String scientificNameEn;
  final String dose;
  final String groupNameAr;
  final String groupNameEn;
  final DateTime startDate;
  final DateTime endDate;
  final String status;
  final List<int> reminderMinutes;
  final String imageFile;
  final String? userImagePath;

  bool get isActive => status == 'active';
  bool get isUserMedicine => entryType == 'user';

  factory TreatmentSummary.fromMap(
    Map<String, Object?> map,
    List<int> reminderMinutes,
  ) {
    return TreatmentSummary(
      id: map['treatment_plan_id']! as int,
      medicineId: map['medicine_id']! as String,
      medicineStrengthId: map['medicine_strength_id'] as String?,
      entryType: map['entry_type']! as String,
      medicineNameAr: map['medicine_name_ar']! as String,
      medicineNameEn: map['medicine_name_en']! as String,
      scientificNameAr: map['scientific_name_ar']! as String,
      scientificNameEn: map['scientific_name_en']! as String,
      dose: (map['dose'] as String?) ?? '',
      groupNameAr: map['group_name_ar']! as String,
      groupNameEn: map['group_name_en']! as String,
      startDate: DateTime.parse(map['start_date']! as String),
      endDate: DateTime.parse(map['end_date']! as String),
      status: map['status']! as String,
      reminderMinutes: List<int>.unmodifiable(reminderMinutes),
      imageFile: (map['image_file'] as String?) ?? 'not_applicable',
      userImagePath: map['user_image_path'] as String?,
    );
  }
}
