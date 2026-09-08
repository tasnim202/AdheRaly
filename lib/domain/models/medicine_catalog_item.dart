class MedicineStrength {
  const MedicineStrength({
    required this.id,
    required this.value,
    required this.sortOrder,
  });

  final String id;
  final String value;
  final int sortOrder;

  factory MedicineStrength.fromMap(Map<String, Object?> map) {
    return MedicineStrength(
      id: map['strength_id']! as String,
      value: map['strength']! as String,
      sortOrder: map['strength_sort_order']! as int,
    );
  }
}

class MedicineCatalogItem {
  const MedicineCatalogItem({
    required this.id,
    required this.scientificNameAr,
    required this.scientificNameEn,
    required this.tradeNameAr,
    required this.tradeNameEn,
    required this.descriptionAr,
    required this.descriptionEn,
    required this.imageFile,
    required this.reviewStatus,
    required this.strengths,
    this.userImagePath,
  });

  final String id;
  final String scientificNameAr;
  final String scientificNameEn;
  final String tradeNameAr;
  final String tradeNameEn;
  final String descriptionAr;
  final String descriptionEn;
  final String imageFile;
  final String? userImagePath;
  final String reviewStatus;
  final List<MedicineStrength> strengths;

  bool get isApproved => reviewStatus == 'approved';
  bool get hasReadyImage =>
      imageFile != 'not_applicable' && !imageFile.startsWith('pending/');
  bool get hasUserImage => userImagePath?.trim().isNotEmpty ?? false;

  MedicineCatalogItem copyWith({
    String? userImagePath,
    bool clearUserImage = false,
  }) {
    return MedicineCatalogItem(
      id: id,
      scientificNameAr: scientificNameAr,
      scientificNameEn: scientificNameEn,
      tradeNameAr: tradeNameAr,
      tradeNameEn: tradeNameEn,
      descriptionAr: descriptionAr,
      descriptionEn: descriptionEn,
      imageFile: imageFile,
      userImagePath:
          clearUserImage ? null : (userImagePath ?? this.userImagePath),
      reviewStatus: reviewStatus,
      strengths: strengths,
    );
  }
}
