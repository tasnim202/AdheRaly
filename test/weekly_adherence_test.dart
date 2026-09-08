import 'package:flutter_test/flutter_test.dart';

import 'package:hypertension_reminder/domain/models/weekly_adherence.dart';

void main() {
  final DateTime today = DateTime(2026, 9, 5);

  test('classifies completed, partial, missed, and future days', () {
    expect(
      WeeklyAdherenceDay(
        date: today,
        totalDoses: 2,
        takenDoses: 2,
        missedDoses: 0,
      ).statusAt(today),
      WeeklyAdherenceStatus.complete,
    );
    expect(
      WeeklyAdherenceDay(
        date: today,
        totalDoses: 2,
        takenDoses: 1,
        missedDoses: 1,
      ).statusAt(today),
      WeeklyAdherenceStatus.partial,
    );
    expect(
      WeeklyAdherenceDay(
        date: today,
        totalDoses: 2,
        takenDoses: 0,
        missedDoses: 2,
      ).statusAt(today),
      WeeklyAdherenceStatus.missed,
    );
    expect(
      WeeklyAdherenceDay(
        date: today.add(const Duration(days: 1)),
        totalDoses: 1,
        takenDoses: 0,
        missedDoses: 0,
      ).statusAt(today),
      WeeklyAdherenceStatus.scheduled,
    );
  });

  test('days without doses remain neutral', () {
    expect(
      WeeklyAdherenceDay(
        date: today,
        totalDoses: 0,
        takenDoses: 0,
        missedDoses: 0,
      ).statusAt(today),
      WeeklyAdherenceStatus.noDoses,
    );
  });
}
