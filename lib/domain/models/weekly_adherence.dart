enum WeeklyAdherenceStatus {
  noDoses,
  scheduled,
  complete,
  partial,
  missed,
}

class WeeklyAdherenceDay {
  const WeeklyAdherenceDay({
    required this.date,
    required this.totalDoses,
    required this.takenDoses,
    required this.missedDoses,
  });

  final DateTime date;
  final int totalDoses;
  final int takenDoses;
  final int missedDoses;

  WeeklyAdherenceStatus statusAt(DateTime nowLocal) {
    final DateTime today = DateTime(
      nowLocal.year,
      nowLocal.month,
      nowLocal.day,
    );
    final DateTime day = DateTime(date.year, date.month, date.day);
    if (totalDoses == 0) {
      return WeeklyAdherenceStatus.noDoses;
    }
    if (day.isAfter(today)) {
      return WeeklyAdherenceStatus.scheduled;
    }
    if (takenDoses == totalDoses) {
      return WeeklyAdherenceStatus.complete;
    }
    if (takenDoses > 0) {
      return WeeklyAdherenceStatus.partial;
    }
    if (missedDoses > 0) {
      return WeeklyAdherenceStatus.missed;
    }
    return WeeklyAdherenceStatus.scheduled;
  }
}
