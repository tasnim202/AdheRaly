import 'package:flutter_test/flutter_test.dart';
import 'package:hypertension_reminder/notifications/notification_plan.dart';

void main() {
  test('iOS maximises primary coverage and keeps the nearest retries', () {
    final DateTime now = DateTime.utc(2026, 8, 29, 8);
    final List<NotificationPlanCandidate> candidates =
        <NotificationPlanCandidate>[];

    // 42 doses spread across the horizon; all primaries can fit in the
    // 63 medication slots, while only the nearest retries should use the rest.
    for (int dose = 0; dose < 42; dose++) {
      final DateTime primary = now.add(Duration(hours: dose * 18 + 1));
      for (int alert = 0; alert < 4; alert++) {
        candidates.add(
          NotificationPlanCandidate(
            doseEventId: dose + 1,
            kind: alert == 0 ? 'primary' : 'repeat_$alert',
            alertIndex: alert,
            scheduledUtc: primary.add(Duration(minutes: alert * 5)),
          ),
        );
      }
    }

    final List<NotificationPlanCandidate> selected =
        selectIosNotificationCandidates(
      candidates: candidates.reversed.toList(),
      nowUtc: now,
    );

    expect(selected, hasLength(63));
    expect(
      selected.where(
        (NotificationPlanCandidate value) => value.isPrimary,
      ),
      hasLength(42),
    );
    expect(
      selected.where(
        (NotificationPlanCandidate value) => !value.isPrimary,
      ),
      hasLength(21),
    );
    for (int index = 1; index < selected.length; index++) {
      expect(
        compareNotificationCandidates(selected[index - 1], selected[index]),
        lessThanOrEqualTo(0),
      );
    }
  });

  test('Android reserves most bounded alarm capacity for primaries', () {
    final DateTime now = DateTime.utc(2026, 9, 5, 2);
    final List<NotificationPlanCandidate> candidates =
        <NotificationPlanCandidate>[];

    for (int dose = 0; dose < 132; dose++) {
      final DateTime primary = now.add(Duration(hours: dose * 3 + 1));
      for (int alert = 0; alert < 4; alert++) {
        candidates.add(
          NotificationPlanCandidate(
            doseEventId: dose + 1,
            kind: alert == 0 ? 'primary' : 'repeat_$alert',
            alertIndex: alert,
            scheduledUtc: primary.add(Duration(minutes: alert * 5)),
          ),
        );
      }
    }

    final List<NotificationPlanCandidate> selected =
        selectAndroidNotificationCandidates(
      candidates: candidates.reversed.toList(),
      nowUtc: now,
    );

    expect(selected, hasLength(95));
    expect(
      selected.where(
        (NotificationPlanCandidate value) => value.isPrimary,
      ),
      hasLength(71),
    );
    expect(
      selected.where(
        (NotificationPlanCandidate value) => !value.isPrimary,
      ),
      hasLength(24),
    );
  });

  test('an explicit snooze survives an aggressively small queue', () {
    final DateTime now = DateTime.utc(2026, 9, 8, 20);
    final List<NotificationPlanCandidate> candidates =
        <NotificationPlanCandidate>[
      NotificationPlanCandidate(
        doseEventId: 99,
        kind: 'snooze',
        alertIndex: 4,
        scheduledUtc: now.add(const Duration(minutes: 5)),
      ),
      for (int index = 0; index < 20; index++)
        NotificationPlanCandidate(
          doseEventId: index + 1,
          kind: 'primary',
          alertIndex: 0,
          scheduledUtc: now.add(Duration(hours: index + 1)),
        ),
    ];

    final List<NotificationPlanCandidate> selected =
        selectIosNotificationCandidates(
      candidates: candidates,
      nowUtc: now,
      limit: 4,
    );

    expect(selected, hasLength(4));
    expect(selected.any((NotificationPlanCandidate value) => value.isSnooze),
        isTrue);
  });
}
