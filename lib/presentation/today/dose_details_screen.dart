import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../data/repositories/dose_event_repository.dart';
import '../../domain/models/dose_record.dart';
import '../../l10n/app_strings.dart';
import '../../notifications/medication_notification_scheduler.dart';
import '../widgets/medication_image.dart';
import 'dose_celebration.dart';

class DoseDetailsScreen extends StatefulWidget {
  const DoseDetailsScreen({
    required this.doseEventId,
    required this.repository,
    super.key,
  });

  final int doseEventId;
  final DoseEventRepository repository;

  @override
  State<DoseDetailsScreen> createState() => _DoseDetailsScreenState();
}

class _DoseDetailsScreenState extends State<DoseDetailsScreen> {
  late Future<DoseRecord?> _dose;
  bool _updating = false;

  @override
  void initState() {
    super.initState();
    _dose = _loadDose();
  }

  Future<DoseRecord?> _loadDose() async {
    await widget.repository.markOverdueAsMissed(
      DateTime.now().toUtc().subtract(const Duration(hours: 1)),
    );
    return widget.repository.getById(widget.doseEventId);
  }

  void _reload() {
    setState(() {
      _dose = _loadDose();
    });
  }

  Future<void> _markTaken(DoseRecord dose) async {
    setState(() {
      _updating = true;
    });
    try {
      await widget.repository.markTaken(dose.id, DateTime.now().toUtc());
      try {
        await MedicationNotificationScheduler.instance.cancelDose(dose.id);
      } on Object {
        // The dose stays recorded even if the platform cancellation fails.
      }
      if (!mounted) {
        return;
      }
      const List<String> messageKeys = <String>[
        'celebrationWellDone',
        'celebrationGreat',
        'celebrationExcellent',
        'celebrationKeepGoing',
      ];
      await showDoseCelebration(
        context: context,
        message: context.strings.text(
          messageKeys[dose.id.abs() % messageKeys.length],
        ),
        subtitle: context.strings.text('celebrationSubtitle'),
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.strings.text('doseUpdateFailed'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _updating = false;
        });
      }
    }
  }

  Future<void> _snooze(DoseRecord dose) async {
    setState(() {
      _updating = true;
    });
    try {
      await MedicationNotificationScheduler.instance.snoozeDose(dose);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.strings.text('snoozeScheduled'))),
      );
      Navigator.of(context).pop(true);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.strings.text('snoozeFailed'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _updating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.strings.text('doseDetails'))),
      body: FutureBuilder<DoseRecord?>(
        future: _dose,
        builder: (
          BuildContext context,
          AsyncSnapshot<DoseRecord?> snapshot,
        ) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _DoseDetailsError(onRetry: _reload);
          }
          final DoseRecord? dose = snapshot.data;
          if (dose == null) {
            return Center(child: Text(context.strings.text('doseNotFound')));
          }
          return DoseDetailsContent(
            dose: dose,
            updating: _updating,
            onMarkTaken: () => _markTaken(dose),
            onSnooze: () => _snooze(dose),
          );
        },
      ),
    );
  }
}

class DoseDetailsContent extends StatelessWidget {
  const DoseDetailsContent({
    required this.dose,
    required this.updating,
    required this.onMarkTaken,
    required this.onSnooze,
    super.key,
  });

  final DoseRecord dose;
  final bool updating;
  final VoidCallback onMarkTaken;
  final VoidCallback onSnooze;

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final _DoseDetailsStatus status = _statusFor(dose, DateTime.now());
    final bool canAct = status == _DoseDetailsStatus.due;
    final bool canSnooze = canAct && dose.snoozeCount < 3;
    final String tradeName = isArabic ? dose.tradeNameAr : dose.tradeNameEn;
    final String scientificName =
        isArabic ? dose.scientificNameAr : dose.scientificNameEn;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        36 + MediaQuery.paddingOf(context).bottom,
      ),
      children: <Widget>[
        _DoseImage(dose: dose, semanticLabel: tradeName),
        const SizedBox(height: 22),
        Text(
          tradeName,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w900,
              ),
        ),
        const SizedBox(height: 6),
        Text(
          scientificName,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 24),
        _DetailRow(
          icon: Icons.medication_outlined,
          label: context.strings.text('prescribedStrength'),
          value: dose.dose.isEmpty
              ? context.strings.text('notSpecified')
              : dose.dose,
        ),
        _DetailRow(
          icon: Icons.schedule_outlined,
          label: context.strings.text('scheduledTime'),
          value: TimeOfDay.fromDateTime(
            dose.status == DoseStatus.pending
                ? dose.effectiveDueLocal
                : dose.scheduledForLocal,
          ).format(context),
        ),
        _DetailRow(
          icon: _statusIcon(status),
          label: context.strings.text('doseStatus'),
          value: context.strings.text(_statusKey(status)),
        ),
        const SizedBox(height: 18),
        if (canAct) ...<Widget>[
          FilledButton.icon(
            onPressed: updating ? null : onMarkTaken,
            icon: updating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_circle_outline),
            label: Text(context.strings.text('takeMedicine')),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: updating || !canSnooze ? null : onSnooze,
            icon: const Icon(Icons.snooze_outlined),
            label: Text(context.strings.text('remindMeInFiveMinutes')),
          ),
          const SizedBox(height: 8),
          Text(
            canSnooze
                ? context.strings.text(
                    'snoozesRemaining',
                    <String, String>{
                      'count': '${3 - dose.snoozeCount}',
                    },
                  )
                : context.strings.text('snoozeLimitReached'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        if (status == _DoseDetailsStatus.missed) ...<Widget>[
          const SizedBox(height: 8),
          _SafetyNote(text: context.strings.text('missedDoseAdvice')),
        ],
        if (status == _DoseDetailsStatus.upcoming) ...<Widget>[
          const SizedBox(height: 8),
          _SafetyNote(
              text: context.strings.text('doseActionsAvailableWhenDue')),
        ],
      ],
    );
  }

  _DoseDetailsStatus _statusFor(DoseRecord dose, DateTime now) {
    if (dose.status == DoseStatus.taken) {
      return _DoseDetailsStatus.taken;
    }
    if (dose.status == DoseStatus.missed) {
      return _DoseDetailsStatus.missed;
    }
    if (dose.effectiveDueLocal.isAfter(now)) {
      return _DoseDetailsStatus.upcoming;
    }
    return _DoseDetailsStatus.due;
  }

  String _statusKey(_DoseDetailsStatus status) {
    return switch (status) {
      _DoseDetailsStatus.upcoming => 'upcoming',
      _DoseDetailsStatus.due => 'due',
      _DoseDetailsStatus.taken => 'taken',
      _DoseDetailsStatus.missed => 'missed',
    };
  }

  IconData _statusIcon(_DoseDetailsStatus status) {
    return switch (status) {
      _DoseDetailsStatus.upcoming => Icons.schedule_outlined,
      _DoseDetailsStatus.due => Icons.notifications_active_outlined,
      _DoseDetailsStatus.taken => Icons.check_circle_outline,
      _DoseDetailsStatus.missed => Icons.error_outline,
    };
  }
}

class _DoseImage extends StatelessWidget {
  const _DoseImage({required this.dose, required this.semanticLabel});

  final DoseRecord dose;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final BorderRadius borderRadius = BorderRadius.circular(20);
    return Semantics(
      image: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 210),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primaryContainer,
          borderRadius: borderRadius,
        ),
        clipBehavior: Clip.antiAlias,
        child: MedicationImage(
          imageFile: dose.imageFile,
          userImagePath: dose.userImagePath,
          excludeFromSemantics: true,
          placeholderBuilder: (_) => const _DoseImagePlaceholder(),
        ),
      ),
    );
  }
}

class _DoseImagePlaceholder extends StatelessWidget {
  const _DoseImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.medication_liquid_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 10),
            Text(
              context.strings.text('noMedicineImage'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Icon(icon),
        title: Text(label),
        subtitle: Text(
          value,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _SafetyNote extends StatelessWidget {
  const _SafetyNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.statusColors.warningContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.health_and_safety_outlined,
            color: context.statusColors.onWarningContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: context.statusColors.onWarningContainer,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DoseDetailsError extends StatelessWidget {
  const _DoseDetailsError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(context.strings.text('doseDetailsLoadError')),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: onRetry,
            child: Text(context.strings.text('reload')),
          ),
        ],
      ),
    );
  }
}

enum _DoseDetailsStatus { upcoming, due, taken, missed }
