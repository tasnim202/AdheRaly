import 'package:flutter_test/flutter_test.dart';
import 'package:hypertension_reminder/domain/services/daily_reminder_limit.dart';

void main() {
  test('non-overlapping plans do not consume the same daily capacity', () {
    final bool exceeds = exceedsConcurrentDailyReminderLimit(
      existing: <DailyReminderInterval>[
        DailyReminderInterval(
          startDate: DateTime(2026, 1, 1),
          endDate: DateTime(2026, 1, 31),
          dailyTimes: 12,
        ),
      ],
      requested: DailyReminderInterval(
        startDate: DateTime(2026, 2, 1),
        endDate: DateTime(2026, 2, 28),
        dailyTimes: 12,
      ),
      maximum: 12,
    );

    expect(exceeds, isFalse);
  });

  test('overlapping plans are rejected only when concurrency exceeds limit',
      () {
    final List<DailyReminderInterval> existing = <DailyReminderInterval>[
      DailyReminderInterval(
        startDate: DateTime(2026, 1, 1),
        endDate: DateTime(2026, 1, 31),
        dailyTimes: 8,
      ),
    ];

    expect(
      exceedsConcurrentDailyReminderLimit(
        existing: existing,
        requested: DailyReminderInterval(
          startDate: DateTime(2026, 1, 15),
          endDate: DateTime(2026, 2, 15),
          dailyTimes: 4,
        ),
        maximum: 12,
      ),
      isFalse,
    );
    expect(
      exceedsConcurrentDailyReminderLimit(
        existing: existing,
        requested: DailyReminderInterval(
          startDate: DateTime(2026, 1, 15),
          endDate: DateTime(2026, 2, 15),
          dailyTimes: 5,
        ),
        maximum: 12,
      ),
      isTrue,
    );
  });
}
