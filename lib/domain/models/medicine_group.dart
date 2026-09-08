class MedicineGroup {
  const MedicineGroup({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.sortOrder,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final int sortOrder;

  factory MedicineGroup.fromMap(Map<String, Object?> map) {
    return MedicineGroup(
      id: map['group_id']! as String,
      nameAr: map['name_ar']! as String,
      nameEn: map['name_en']! as String,
      sortOrder: map['sort_order']! as int,
    );
  }
}
