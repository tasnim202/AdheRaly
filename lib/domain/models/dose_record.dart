enum DoseStatus {
  pending,
  taken,
  missed;

  static DoseStatus fromDatabase(String value) {
    return DoseStatus.values.byName(value);
  }
}

class DoseRecord {
  const DoseRecord({
    required this.id,
    required this.treatmentPlanId,
    required this.reminderTimeId,
    required this.medicineId,
    required this.scientificNameAr,
    required this.scientificNameEn,
    required this.tradeNameAr,
    required this.tradeNameEn,
    required this.dose,
    required this.imageFile,
    required this.scheduledForUtc,
    required this.status,
    required this.snoozeCount,
    this.userImagePath,
    this.lastSnoozedAtUtc,
    this.snoozedUntilUtc,
  });

  final int id;
  final int treatmentPlanId;
  final int reminderTimeId;
  final String medicineId;
  final String scientificNameAr;
  final String scientificNameEn;
  final String tradeNameAr;
  final String tradeNameEn;
  final String dose;
  final String imageFile;
  final String? userImagePath;
  final DateTime scheduledForUtc;
  final DoseStatus status;
  final int snoozeCount;
  final DateTime? lastSnoozedAtUtc;
  final DateTime? snoozedUntilUtc;

  factory DoseRecord.fromMap(Map<String, Object?> map) {
    return DoseRecord(
      id: map['dose_event_id']! as int,
      treatmentPlanId: map['treatment_plan_id']! as int,
      reminderTimeId: map['reminder_time_id']! as int,
      medicineId: map['medicine_id']! as String,
      scientificNameAr: map['scientific_name_ar']! as String,
      scientificNameEn: map['scientific_name_en']! as String,
      tradeNameAr: map['trade_name_ar']! as String,
      tradeNameEn: map['trade_name_en']! as String,
      dose: (map['dose'] as String?) ?? '',
      imageFile: map['image_file']! as String,
      userImagePath: map['user_image_path'] as String?,
      scheduledForUtc: DateTime.fromMillisecondsSinceEpoch(
        map['scheduled_for_utc_ms']! as int,
        isUtc: true,
      ),
      status: DoseStatus.fromDatabase(map['status']! as String),
      snoozeCount: map['snooze_count']! as int,
      lastSnoozedAtUtc: _utcFromMilliseconds(
        map['last_snoozed_at_utc_ms'] as int?,
      ),
      snoozedUntilUtc: _utcFromMilliseconds(
        map['snoozed_until_utc_ms'] as int?,
      ),
    );
  }

  DateTime get scheduledForLocal => scheduledForUtc.toLocal();

  /// The time at which a pending dose is currently actionable.
  ///
  /// A snoozed dose is intentionally treated as upcoming until the snooze
  /// deadline is reached; otherwise the original scheduled time is used.
  DateTime get effectiveDueUtc => snoozedUntilUtc ?? scheduledForUtc;

  DateTime get effectiveDueLocal => effectiveDueUtc.toLocal();

  bool get hasReadyImage =>
      imageFile != 'not_applicable' && !imageFile.startsWith('pending/');
  bool get hasUserImage => userImagePath?.trim().isNotEmpty ?? false;
}

DateTime? _utcFromMilliseconds(int? value) {
  if (value == null) {
    return null;
  }
  return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
}
