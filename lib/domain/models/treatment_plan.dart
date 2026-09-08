class TreatmentPlanDraft {
  TreatmentPlanDraft({
    required this.medicineId,
    this.medicineStrengthId,
    required this.startDate,
    required this.endDate,
    required Iterable<int> reminderMinutes,
  }) : reminderMinutes = List<int>.unmodifiable(
          reminderMinutes.toSet().toList()..sort(),
        ) {
    if (medicineId.trim().isEmpty) {
      throw ArgumentError.value(medicineId, 'medicineId', 'Cannot be empty.');
    }
    if (medicineStrengthId != null && medicineStrengthId!.trim().isEmpty) {
      throw ArgumentError.value(
        medicineStrengthId,
        'medicineStrengthId',
        'Cannot be empty when supplied.',
      );
    }
    if (_dateOnly(startDate).isAfter(_dateOnly(endDate))) {
      throw ArgumentError('The treatment start date must not follow its end.');
    }
    if (this.reminderMinutes.isEmpty || this.reminderMinutes.length > 12) {
      throw ArgumentError('A treatment requires between 1 and 12 daily times.');
    }
    if (this.reminderMinutes.any((int minute) => minute < 0 || minute > 1439)) {
      throw ArgumentError('Reminder minutes must be between 0 and 1439.');
    }
  }

  final String medicineId;
  final String? medicineStrengthId;
  final DateTime startDate;
  final DateTime endDate;
  final List<int> reminderMinutes;

  String get startDateSql => _formatDate(startDate);
  String get endDateSql => _formatDate(endDate);

  static DateTime _dateOnly(DateTime value) {
    return DateTime(value.year, value.month, value.day);
  }

  static String _formatDate(DateTime value) {
    final String month = value.month.toString().padLeft(2, '0');
    final String day = value.day.toString().padLeft(2, '0');
    return '${value.year.toString().padLeft(4, '0')}-$month-$day';
  }
}

class TreatmentPlanRecord {
  const TreatmentPlanRecord({
    required this.id,
    required this.medicineId,
    required this.startDate,
    required this.endDate,
    required this.status,
  });

  final int id;
  final String medicineId;
  final DateTime startDate;
  final DateTime endDate;
  final String status;

  factory TreatmentPlanRecord.fromMap(Map<String, Object?> map) {
    return TreatmentPlanRecord(
      id: map['treatment_plan_id']! as int,
      medicineId: map['medicine_id']! as String,
      startDate: DateTime.parse(map['start_date']! as String),
      endDate: DateTime.parse(map['end_date']! as String),
      status: map['status']! as String,
    );
  }
}
