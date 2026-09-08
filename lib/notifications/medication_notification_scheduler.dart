import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:sqflite/sqflite.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../data/database/app_database.dart';
import '../data/repositories/app_settings_repository.dart';
import '../data/repositories/dose_event_repository.dart';
import '../domain/models/app_preferences.dart';
import '../domain/models/dose_record.dart';
import 'notification_plan.dart';

class MedicationNotificationScheduler {
  MedicationNotificationScheduler._();

  static final MedicationNotificationScheduler instance =
      MedicationNotificationScheduler._();

  static const String _channelId = 'medication_reminders';
  static const int _scheduleHorizonDays = 31;
  // Leave one platform slot available for a safety-net reminder that asks the
  // user to reopen the app before the bounded local-notification queue runs out.
  static const int _iosMedicationNotificationLimit = 63;
  static const int _androidMedicationNotificationLimit = 95;
  static const int _coverageRefreshNotificationId = 1900000001;
  static const List<({String kind, int minutes, int index})> _alerts =
      <({String kind, int minutes, int index})>[
    (kind: 'primary', minutes: 0, index: 0),
    (kind: 'repeat_1', minutes: 5, index: 1),
    (kind: 'repeat_2', minutes: 10, index: 2),
    (kind: 'repeat_3', minutes: 15, index: 3),
  ];

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  Future<void>? _activeSynchronization;
  int? _pendingDoseEventId;
  void Function(int doseEventId)? onDoseSelected;

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    tz_data.initializeTimeZones();
    await _refreshTimeZone();

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings darwinSettings =
        DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const InitializationSettings settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
    );
    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
    );

    final NotificationAppLaunchDetails? launchDetails =
        await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp ?? false) {
      _capturePayload(launchDetails?.notificationResponse?.payload);
    }
    _initialized = true;
  }

  Future<bool> requestPermissionsAndSynchronize() async {
    await initialize();
    bool allowed = true;
    bool exactAlarmsAllowed = true;

    final AndroidFlutterLocalNotificationsPlugin? android =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      allowed = (await android.requestNotificationsPermission()) ?? true;
      if (allowed) {
        exactAlarmsAllowed = await _ensureAndroidExactAlarmPermission(android);
      }
    }

    final IOSFlutterLocalNotificationsPlugin? ios =
        _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      final bool iosAllowed = await ios.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
      allowed = allowed && iosAllowed;
    }

    if (allowed) {
      await synchronizeUpcoming();
    }
    return allowed && exactAlarmsAllowed;
  }

  Future<bool> synchronizeIfPermitted() async {
    final bool allowed = await areNotificationsEnabled();
    if (allowed) {
      await synchronizeUpcoming();
    }
    return allowed;
  }

  Future<bool> areNotificationsEnabled() async {
    await initialize();

    final AndroidFlutterLocalNotificationsPlugin? android =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      return await android.areNotificationsEnabled() ?? false;
    }

    final IOSFlutterLocalNotificationsPlugin? ios =
        _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      final NotificationsEnabledOptions? options = await ios.checkPermissions();
      return options?.isEnabled ?? false;
    }

    return false;
  }

  /// Whether notification display and reliable exact scheduling are enabled.
  ///
  /// Android can allow notifications while separately denying exact alarms.
  /// In that case we still keep an inexact fallback scheduled, but the UI
  /// should ask the user to finish enabling reliable medication reminders.
  Future<bool> areRemindersReady() async {
    final bool notificationsEnabled = await areNotificationsEnabled();
    if (!notificationsEnabled) {
      return false;
    }

    final AndroidFlutterLocalNotificationsPlugin? android =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) {
      return true;
    }
    return (await android.canScheduleExactNotifications()) ?? true;
  }

  Future<bool> _ensureAndroidExactAlarmPermission(
    AndroidFlutterLocalNotificationsPlugin android,
  ) async {
    bool canScheduleExact =
        (await android.canScheduleExactNotifications()) ?? true;
    if (canScheduleExact) {
      return true;
    }

    await android.requestExactAlarmsPermission();
    canScheduleExact = (await android.canScheduleExactNotifications()) ?? false;
    return canScheduleExact;
  }

  Future<void> synchronizeToday() async {
    await synchronizeUpcoming();
  }

  Future<void> synchronizeUpcoming() async {
    await initialize();
    final Future<void>? running = _activeSynchronization;
    if (running != null) {
      await running;
      return;
    }
    final Future<void> synchronization = _performSynchronization();
    _activeSynchronization = synchronization;
    try {
      await synchronization;
    } finally {
      if (identical(_activeSynchronization, synchronization)) {
        _activeSynchronization = null;
      }
    }
  }

  Future<void> _performSynchronization() async {
    final String timeZoneIdentifier = await _refreshTimeZone();
    final DoseEventRepository doseEvents = DoseEventRepository();
    final DateTime nowUtc = DateTime.now().toUtc();
    final DateTime windowStartLocal = DateTime.now();
    final List<int> previouslyScheduledIds =
        await _pendingScheduledNotificationIds();
    // Free the reserved safety-net slot before replacing the medication plan.
    await _plugin.cancel(id: _coverageRefreshNotificationId);
    final bool timeZoneChanged =
        await _pendingEventsUseDifferentTimeZone(timeZoneIdentifier);
    if (timeZoneChanged) {
      // Remove stale pending events before overdue processing. Otherwise an
      // event generated in the previous timezone can become a phantom miss.
      await doseEvents.deletePendingFromOtherTimeZones(timeZoneIdentifier);
    }
    await doseEvents.markOverdueAsMissed(
      nowUtc.subtract(const Duration(hours: 1)),
    );
    final List<DoseRecord> doses = await doseEvents.prepareWindow(
      startLocal: windowStartLocal,
      days: _scheduleHorizonDays,
      timezoneId: timeZoneIdentifier,
      rebuildPending: timeZoneChanged,
    );

    final List<NotificationPlanCandidate> candidates =
        <NotificationPlanCandidate>[];
    for (final DoseRecord dose in doses) {
      final DateTime? snoozedUntilUtc = dose.snoozedUntilUtc;
      if (snoozedUntilUtc != null) {
        if (snoozedUntilUtc.isAfter(nowUtc)) {
          candidates.add(
            NotificationPlanCandidate(
              doseEventId: dose.id,
              kind: 'snooze',
              alertIndex: 4,
              scheduledUtc: snoozedUntilUtc,
            ),
          );
        }
        continue;
      }
      for (final ({String kind, int minutes, int index}) alert in _alerts) {
        final DateTime scheduledUtc =
            dose.scheduledForUtc.add(Duration(minutes: alert.minutes));
        if (scheduledUtc.isAfter(nowUtc)) {
          candidates.add(
            NotificationPlanCandidate(
              doseEventId: dose.id,
              kind: alert.kind,
              alertIndex: alert.index,
              scheduledUtc: scheduledUtc,
            ),
          );
        }
      }
    }
    candidates.sort(compareNotificationCandidates);

    final bool isIos = _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>() !=
        null;
    final List<NotificationPlanCandidate> selected = isIos
        ? selectIosNotificationCandidates(
            candidates: candidates,
            nowUtc: nowUtc,
            limit: _iosMedicationNotificationLimit,
          )
        : selectAndroidNotificationCandidates(
            candidates: candidates,
            nowUtc: nowUtc,
            limit: _androidMedicationNotificationLimit,
          );
    final AndroidScheduleMode androidMode = await _androidScheduleMode();
    final AppPreferences preferences = await AppSettingsRepository().load();
    final bool isArabic = preferences.language == AppLanguage.arabic;
    final String channelName =
        isArabic ? 'مواعيد الأدوية' : 'Medication reminders';
    final String channelDescription = isArabic
        ? 'تنبيهات عامة لمراجعة مواعيد الأدوية'
        : 'General medication reminder notifications';
    final Set<int> selectedNotificationIds = <int>{};
    final Set<int> scheduledDuringRun = <int>{};
    try {
      for (final NotificationPlanCandidate candidate in selected) {
        if (!candidate.scheduledUtc.isAfter(DateTime.now().toUtc())) {
          continue;
        }
        final int notificationId =
            _notificationId(candidate.doseEventId, candidate.alertIndex);
        selectedNotificationIds.add(notificationId);
        await _plugin.zonedSchedule(
          id: notificationId,
          title: isArabic ? 'موعد الدواء' : 'Medication time',
          body: isArabic
              ? 'حان وقت مراجعة موعد الدواء. التفاصيل متاحة داخل التطبيق.'
              : 'It is time to review your medication. '
                  'Open the app for details.',
          scheduledDate: tz.TZDateTime.from(candidate.scheduledUtc, tz.local),
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              _channelId,
              channelName,
              channelDescription: channelDescription,
              importance: Importance.max,
              priority: Priority.high,
              visibility: NotificationVisibility.private,
            ),
            iOS: const DarwinNotificationDetails(
              presentAlert: true,
              presentBadge: true,
              presentSound: true,
              threadIdentifier: 'medication_reminders',
            ),
          ),
          androidScheduleMode: androidMode,
          payload: 'dose:${candidate.doseEventId}',
        );
        scheduledDuringRun.add(notificationId);
        await _saveScheduledNotification(
          notificationId: notificationId,
          doseEventId: candidate.doseEventId,
          kind: candidate.kind,
          scheduledUtc: candidate.scheduledUtc,
        );
      }
    } on Object {
      try {
        await _cancelNewSchedulesAfterFailure(
          scheduledDuringRun: scheduledDuringRun,
          previouslyScheduledIds: previouslyScheduledIds.toSet(),
        );
      } on Object {
        // Preserve the original scheduling error for the caller.
      }
      rethrow;
    }
    await _cancelObsoleteSchedules(
      previouslyScheduledIds: previouslyScheduledIds,
      selectedNotificationIds: selectedNotificationIds,
    );
    try {
      await _updateCoverageRefreshReminder(
        allCandidateCount: candidates.length,
        selected: selected,
        nowUtc: nowUtc,
        isArabic: isArabic,
        androidMode: androidMode,
        channelName: channelName,
        channelDescription: channelDescription,
      );
    } on Object {
      // Medication reminders are the priority. A later synchronization can
      // retry the coverage warning if the platform rejected this one.
    }
    try {
      await doseEvents.cleanupObsoletePendingWindow(
        startLocal: windowStartLocal,
        days: _scheduleHorizonDays,
        timezoneId: timeZoneIdentifier,
        removeDifferentTimezone: timeZoneChanged,
      );
    } on Object {
      // Stale rows are filtered from the UI and can be cleaned on next sync.
    }
  }

  Future<void> _updateCoverageRefreshReminder({
    required int allCandidateCount,
    required List<NotificationPlanCandidate> selected,
    required DateTime nowUtc,
    required bool isArabic,
    required AndroidScheduleMode androidMode,
    required String channelName,
    required String channelDescription,
  }) async {
    // Always remove the previous safety-net reminder before calculating the
    // new coverage edge. It is not stored in scheduled_notifications because
    // it is not associated with a dose event.
    await _plugin.cancel(id: _coverageRefreshNotificationId);
    if (allCandidateCount <= selected.length) {
      return;
    }

    final List<NotificationPlanCandidate> primaries = selected
        .where((NotificationPlanCandidate candidate) => candidate.isPrimary)
        .toList(growable: false);
    if (primaries.isEmpty) {
      return;
    }

    DateTime coverageEndUtc = primaries.first.scheduledUtc;
    for (final NotificationPlanCandidate candidate in primaries.skip(1)) {
      if (candidate.scheduledUtc.isAfter(coverageEndUtc)) {
        coverageEndUtc = candidate.scheduledUtc;
      }
    }

    final DateTime earliestWarningUtc =
        nowUtc.add(const Duration(minutes: 30));
    DateTime warningUtc =
        coverageEndUtc.subtract(const Duration(hours: 12));
    if (warningUtc.isBefore(earliestWarningUtc)) {
      warningUtc = earliestWarningUtc;
    }
    if (!warningUtc.isBefore(coverageEndUtc)) {
      return;
    }

    await _plugin.zonedSchedule(
      id: _coverageRefreshNotificationId,
      title: isArabic ? 'تحديث التذكيرات' : 'Refresh reminders',
      body: isArabic
          ? 'افتح التطبيق لتحديث مواعيد التذكيرات القادمة.'
          : 'Open the app to refresh your upcoming reminder schedule.',
      scheduledDate: tz.TZDateTime.from(warningUtc, tz.local),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          channelName,
          channelDescription: channelDescription,
          importance: Importance.high,
          priority: Priority.high,
          visibility: NotificationVisibility.private,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: false,
          presentSound: true,
          threadIdentifier: 'medication_reminders',
        ),
      ),
      androidScheduleMode: androidMode,
      payload: 'maintenance:refresh',
    );
  }

  Future<String> _refreshTimeZone() async {
    final TimezoneInfo deviceTimeZone =
        await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(deviceTimeZone.identifier));
    return deviceTimeZone.identifier;
  }

  Future<bool> _pendingEventsUseDifferentTimeZone(String identifier) async {
    final Database db = await AppDatabase.instance.database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      '''
      SELECT 1
      FROM dose_events
      WHERE status = 'pending'
        AND timezone_id <> ?
      LIMIT 1
      ''',
      <Object?>[identifier],
    );
    return rows.isNotEmpty;
  }

  Future<List<int>> _pendingScheduledNotificationIds() async {
    final Database db = await AppDatabase.instance.database;
    final List<Map<String, Object?>> rows = await db.query(
      'scheduled_notifications',
      columns: <String>['notification_id'],
      where: "state = 'pending'",
    );
    return rows
        .map((Map<String, Object?> row) => row['notification_id']! as int)
        .toList(growable: false);
  }

  Future<void> _cancelObsoleteSchedules({
    required List<int> previouslyScheduledIds,
    required Set<int> selectedNotificationIds,
  }) async {
    for (final int notificationId in previouslyScheduledIds) {
      if (selectedNotificationIds.contains(notificationId)) {
        continue;
      }
      try {
        await _plugin.cancel(id: notificationId);
        final Database db = await AppDatabase.instance.database;
        await db.update(
          'scheduled_notifications',
          <String, Object?>{'state': 'cancelled'},
          where: "notification_id = ? AND state = 'pending'",
          whereArgs: <Object?>[notificationId],
        );
      } on Object {
        // Keep the row pending so a later synchronization retries cancellation.
      }
    }
  }

  Future<void> _cancelNewSchedulesAfterFailure({
    required Set<int> scheduledDuringRun,
    required Set<int> previouslyScheduledIds,
  }) async {
    for (final int notificationId in scheduledDuringRun) {
      if (previouslyScheduledIds.contains(notificationId)) {
        continue;
      }
      try {
        await _plugin.cancel(id: notificationId);
        final Database db = await AppDatabase.instance.database;
        await db.update(
          'scheduled_notifications',
          <String, Object?>{'state': 'cancelled'},
          where: "notification_id = ? AND state = 'pending'",
          whereArgs: <Object?>[notificationId],
        );
      } on Object {
        // A later sync uses the same deterministic identifier and can recover.
      }
    }
  }

  Future<AndroidScheduleMode> _androidScheduleMode() async {
    final AndroidFlutterLocalNotificationsPlugin? android =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    final bool canScheduleExact =
        (await android?.canScheduleExactNotifications()) ?? true;
    return canScheduleExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  Future<void> cancelDose(int doseEventId) async {
    await initialize();
    final Database db = await AppDatabase.instance.database;
    final List<Map<String, Object?>> rows = await db.query(
      'scheduled_notifications',
      columns: <String>['notification_id'],
      where: "dose_event_id = ? AND state = 'pending'",
      whereArgs: <Object?>[doseEventId],
    );
    for (final Map<String, Object?> row in rows) {
      await _plugin.cancel(id: row['notification_id']! as int);
    }
    await db.update(
      'scheduled_notifications',
      <String, Object?>{'state': 'cancelled'},
      where: "dose_event_id = ? AND state = 'pending'",
      whereArgs: <Object?>[doseEventId],
    );
  }

  Future<void> snoozeDose(
    DoseRecord dose, {
    Duration delay = const Duration(minutes: 5),
  }) async {
    if (dose.status != DoseStatus.pending) {
      throw StateError('Only a pending dose can be snoozed.');
    }
    if (delay <= Duration.zero) {
      throw ArgumentError.value(delay, 'delay', 'Must be positive.');
    }

    await initialize();
    final DoseEventRepository doseEvents = DoseEventRepository();
    final DateTime snoozedAtUtc = DateTime.now().toUtc();
    if (dose.effectiveDueUtc.isAfter(snoozedAtUtc)) {
      throw StateError('The dose is not due yet.');
    }
    final DateTime scheduledUtc = snoozedAtUtc.add(delay);
    final SnoozeRegistration registration = await doseEvents.registerSnooze(
      doseEventId: dose.id,
      snoozedAtUtc: snoozedAtUtc,
      snoozedUntilUtc: scheduledUtc,
    );
    final int notificationId = _notificationId(dose.id, 4);
    final AppPreferences preferences = await AppSettingsRepository().load();
    final bool isArabic = preferences.language == AppLanguage.arabic;
    final AndroidScheduleMode androidMode = await _androidScheduleMode();
    try {
      await cancelDose(dose.id);
      await _plugin.zonedSchedule(
        id: notificationId,
        title: isArabic ? 'موعد الدواء' : 'Medication time',
        body: isArabic
            ? 'هذا هو التذكير المطلوب. التفاصيل متاحة داخل التطبيق.'
            : 'This is the reminder you requested. Open the app for details.',
        scheduledDate: tz.TZDateTime.from(scheduledUtc, tz.local),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            isArabic ? 'مواعيد الأدوية' : 'Medication reminders',
            channelDescription: isArabic
                ? 'تنبيهات عامة لمراجعة مواعيد الأدوية'
                : 'General medication reminder notifications',
            importance: Importance.max,
            priority: Priority.high,
            visibility: NotificationVisibility.private,
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
            threadIdentifier: 'medication_reminders',
          ),
        ),
        androidScheduleMode: androidMode,
        payload: 'dose:${dose.id}',
      );
      await _saveScheduledNotification(
        notificationId: notificationId,
        doseEventId: dose.id,
        kind: 'snooze',
        scheduledUtc: scheduledUtc,
      );
    } on Object {
      await _plugin.cancel(id: notificationId);
      await doseEvents.rollbackSnooze(registration);
      try {
        await synchronizeUpcoming();
      } on Object {
        // A later app resume can restore the regular reminder schedule.
      }
      rethrow;
    }
  }

  Future<void> cancelTreatmentPlan(int treatmentPlanId) async {
    await initialize();
    final Database db = await AppDatabase.instance.database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      '''
      SELECT sn.notification_id
      FROM scheduled_notifications sn
      JOIN dose_events de ON de.dose_event_id = sn.dose_event_id
      WHERE de.treatment_plan_id = ?
        AND sn.state = 'pending'
      ''',
      <Object?>[treatmentPlanId],
    );
    for (final Map<String, Object?> row in rows) {
      await _plugin.cancel(id: row['notification_id']! as int);
    }
    await db.rawUpdate(
      '''
      UPDATE scheduled_notifications
      SET state = 'cancelled'
      WHERE state = 'pending'
        AND dose_event_id IN (
          SELECT dose_event_id
          FROM dose_events
          WHERE treatment_plan_id = ?
        )
      ''',
      <Object?>[treatmentPlanId],
    );
  }

  Future<void> cancelAll() async {
    await initialize();
    await _plugin.cancelAll();
    final Database db = await AppDatabase.instance.database;
    await db.update(
      'scheduled_notifications',
      <String, Object?>{'state': 'cancelled'},
      where: "state = 'pending'",
    );
  }

  int? takePendingDoseEventId() {
    final int? value = _pendingDoseEventId;
    _pendingDoseEventId = null;
    return value;
  }

  Future<void> _saveScheduledNotification({
    required int notificationId,
    required int doseEventId,
    required String kind,
    required DateTime scheduledUtc,
  }) async {
    final Database db = await AppDatabase.instance.database;
    await db.insert(
      'scheduled_notifications',
      <String, Object?>{
        'notification_id': notificationId,
        'dose_event_id': doseEventId,
        'notification_kind': kind,
        'scheduled_for_utc_ms': scheduledUtc.millisecondsSinceEpoch,
        'state': 'pending',
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  int _notificationId(int doseEventId, int alertIndex) {
    return (doseEventId % 200000000) * 10 + alertIndex;
  }

  void _onNotificationResponse(NotificationResponse response) {
    _capturePayload(response.payload);
  }

  void _capturePayload(String? payload) {
    if (payload == null || !payload.startsWith('dose:')) {
      return;
    }
    _pendingDoseEventId = int.tryParse(payload.substring('dose:'.length));
    final int? doseEventId = _pendingDoseEventId;
    if (doseEventId != null) {
      onDoseSelected?.call(doseEventId);
    }
  }
}
