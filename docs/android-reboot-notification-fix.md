# Android reboot notification fix

Observed on Samsung SM-A920F / Android 10:
- `ScheduledNotificationBootReceiver` was invoked after `BOOT_COMPLETED`.
- Samsung logged `Too many (100)` and `Too many (200) ... PendingIntent are generated` while restoring AdheRaly alarms.
- A due alarm was dispatched only after the app was launched.

Change:
- Android pending notification cap reduced from 480 to 96.
- Selection now keeps all primary/retry alerts in the next 24 hours, then prioritizes future primary reminders, then fills spare capacity with later repeats.
- Added regression coverage for the bounded Android notification plan.

Rationale:
The app schedules four alarms per dose. A 31-day horizon could restore hundreds of AlarmManager PendingIntents at boot. The bounded plan reduces OEM boot-time restore pressure while preserving near-term retry behavior and maximizing future primary reminder coverage.
