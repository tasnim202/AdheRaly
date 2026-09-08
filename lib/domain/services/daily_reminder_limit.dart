class DailyReminderInterval {
  const DailyReminderInterval({
    required this.startDate,
    required this.endDate,
    required this.dailyTimes,
  });

  final DateTime startDate;
  final DateTime endDate;
  final int dailyTimes;
}

bool exceedsConcurrentDailyReminderLimit({
  required Iterable<DailyReminderInterval> existing,
  required DailyReminderInterval requested,
  required int maximum,
}) {
  final Map<DateTime, int> changes = <DateTime, int>{};

  void addInterval(DailyReminderInterval interval) {
    if (interval.dailyTimes <= 0 ||
        interval.endDate.isBefore(interval.startDate)) {
      return;
    }
    final DateTime start = _dateOnly(interval.startDate);
    final DateTime endExclusive = _dateOnly(interval.endDate).add(
      const Duration(days: 1),
    );
    changes[start] = (changes[start] ?? 0) + interval.dailyTimes;
    changes[endExclusive] = (changes[endExclusive] ?? 0) - interval.dailyTimes;
  }

  for (final DailyReminderInterval interval in existing) {
    addInterval(interval);
  }
  addInterval(requested);

  int concurrent = 0;
  final List<DateTime> dates = changes.keys.toList()..sort();
  for (final DateTime date in dates) {
    concurrent += changes[date]!;
    if (concurrent > maximum) {
      return true;
    }
  }
  return false;
}

DateTime _dateOnly(DateTime value) {
  return DateTime(value.year, value.month, value.day);
}
