class NotificationPlanCandidate {
  const NotificationPlanCandidate({
    required this.doseEventId,
    required this.kind,
    required this.alertIndex,
    required this.scheduledUtc,
  });

  final int doseEventId;
  final String kind;
  final int alertIndex;
  final DateTime scheduledUtc;

  bool get isPrimary => alertIndex == 0;
  bool get isSnooze => kind == 'snooze';
}

/// Selects a bounded iOS plan while maximising future primary-dose coverage.
///
/// iOS accepts only a limited number of pending local notifications per app.
/// We therefore reserve most capacity for primary reminders across future days,
/// while keeping a smaller retry budget for the closest doses. Explicit snoozes
/// always win because the user directly requested them.
List<NotificationPlanCandidate> selectIosNotificationCandidates({
  required List<NotificationPlanCandidate> candidates,
  required DateTime nowUtc,
  int limit = 63,
}) {
  return _selectBoundedNotificationCandidates(
    candidates: candidates,
    nowUtc: nowUtc,
    limit: limit,
    primaryFraction: 0.75,
  );
}

/// Selects a bounded Android plan that avoids excessive AlarmManager entries
/// while preserving primary reminder coverage and the nearest retry alerts.
List<NotificationPlanCandidate> selectAndroidNotificationCandidates({
  required List<NotificationPlanCandidate> candidates,
  required DateTime nowUtc,
  int limit = 95,
}) {
  return _selectBoundedNotificationCandidates(
    candidates: candidates,
    nowUtc: nowUtc,
    limit: limit,
    primaryFraction: 0.75,
  );
}

List<NotificationPlanCandidate> _selectBoundedNotificationCandidates({
  required List<NotificationPlanCandidate> candidates,
  required DateTime nowUtc,
  required int limit,
  required double primaryFraction,
}) {
  if (limit <= 0) {
    return const <NotificationPlanCandidate>[];
  }

  final List<NotificationPlanCandidate> sorted = List.of(candidates)
    ..sort(compareNotificationCandidates);
  if (sorted.length <= limit) {
    return sorted;
  }

  final List<NotificationPlanCandidate> selected =
      <NotificationPlanCandidate>[];
  final Set<String> selectedKeys = <String>{};

  void add(NotificationPlanCandidate candidate) {
    if (selected.length >= limit) {
      return;
    }
    final String key = _candidateKey(candidate);
    if (selectedKeys.add(key)) {
      selected.add(candidate);
    }
  }

  // A snooze is a direct user request, so never sacrifice it for a regular
  // primary/retry when the platform notification queue is constrained.
  for (final NotificationPlanCandidate candidate in sorted) {
    if (candidate.isSnooze && candidate.scheduledUtc.isAfter(nowUtc)) {
      add(candidate);
    }
  }

  final int requestedPrimaryBudget =
      (limit * primaryFraction).floor();
  final int primaryBudget = requestedPrimaryBudget < 1
      ? 1
      : (requestedPrimaryBudget > limit ? limit : requestedPrimaryBudget);

  // First spread primary reminders across as many future doses as possible.
  for (final NotificationPlanCandidate candidate in sorted) {
    if (selected.length >= primaryBudget) {
      break;
    }
    if (candidate.isPrimary) {
      add(candidate);
    }
  }

  // Then spend the reserved retry capacity on the nearest repeat alerts.
  for (final NotificationPlanCandidate candidate in sorted) {
    if (!candidate.isPrimary && !candidate.isSnooze) {
      add(candidate);
    }
  }

  // If there were not enough retries, use every remaining slot for primaries.
  for (final NotificationPlanCandidate candidate in sorted) {
    if (candidate.isPrimary) {
      add(candidate);
    }
  }

  // Finally fill any unusual spare capacity without duplicates.
  for (final NotificationPlanCandidate candidate in sorted) {
    add(candidate);
  }

  selected.sort(compareNotificationCandidates);
  return selected;
}

int compareNotificationCandidates(
  NotificationPlanCandidate first,
  NotificationPlanCandidate second,
) {
  final int byTime = first.scheduledUtc.compareTo(second.scheduledUtc);
  if (byTime != 0) {
    return byTime;
  }
  return first.alertIndex.compareTo(second.alertIndex);
}

String _candidateKey(NotificationPlanCandidate value) {
  return '${value.doseEventId}:${value.alertIndex}:'
      '${value.scheduledUtc.millisecondsSinceEpoch}';
}
