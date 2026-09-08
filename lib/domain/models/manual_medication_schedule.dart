class ManualMedicationScheduleDraft {
  ManualMedicationScheduleDraft({
    required this.groupId,
    required this.medicineName,
    required this.dose,
    required this.startDate,
    required this.endDate,
    required Iterable<int> reminderMinutes,
    this.userImagePath,
  }) : reminderMinutes = List<int>.unmodifiable(
          reminderMinutes.toSet().toList()..sort(),
        ) {
    if (groupId.trim().isEmpty) {
      throw ArgumentError.value(groupId, 'groupId', 'Cannot be empty.');
    }
    if (medicineName.trim().isEmpty) {
      throw ArgumentError.value(
        medicineName,
        'medicineName',
        'Cannot be empty.',
      );
    }
    if (dose.trim().isEmpty) {
      throw ArgumentError.value(dose, 'dose', 'Cannot be empty.');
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

  final String groupId;
  final String medicineName;
  final String dose;
  final DateTime startDate;
  final DateTime endDate;
  final List<int> reminderMinutes;
  final String? userImagePath;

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
