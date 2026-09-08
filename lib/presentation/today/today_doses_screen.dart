import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../data/repositories/dose_event_repository.dart';
import '../../domain/models/dose_record.dart';
import '../../l10n/app_strings.dart';
import '../widgets/adheraly_page_route.dart';
import '../widgets/medication_image.dart';
import 'dose_details_screen.dart';

class TodayDosesScreen extends StatefulWidget {
  const TodayDosesScreen({
    required this.repository,
    required this.refreshListenable,
    super.key,
  });

  final DoseEventRepository repository;
  final Listenable refreshListenable;

  @override
  State<TodayDosesScreen> createState() => _TodayDosesScreenState();
}

class _TodayDosesScreenState extends State<TodayDosesScreen> {
  late Future<List<DoseRecord>> _doses;
  Timer? _clockTimer;
  DateTime _lastClockDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _reload();
    widget.refreshListenable.addListener(_handleExternalRefresh);
    _clockTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _handleClockTick(),
    );
  }

  @override
  void didUpdateWidget(covariant TodayDosesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.refreshListenable, widget.refreshListenable)) {
      oldWidget.refreshListenable.removeListener(_handleExternalRefresh);
      widget.refreshListenable.addListener(_handleExternalRefresh);
    }
  }

  @override
  void dispose() {
    widget.refreshListenable.removeListener(_handleExternalRefresh);
    _clockTimer?.cancel();
    super.dispose();
  }

  void _handleExternalRefresh() {
    if (mounted) {
      _reloadWithState();
    }
  }

  void _handleClockTick() {
    if (!mounted) {
      return;
    }
    final DateTime now = DateTime.now();
    final bool dayChanged = !_sameLocalDate(_lastClockDate, now);
    _lastClockDate = now;
    if (dayChanged) {
      _reloadWithState();
    } else {
      setState(() {});
    }
  }

  bool _sameLocalDate(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  void _reload() {
    _doses = widget.repository.prepareToday(DateTime.now());
  }

  void _reloadWithState() {
    setState(_reload);
  }

  Future<void> _refresh() async {
    _reloadWithState();
    await _doses;
  }

  Future<void> _openDose(DoseRecord dose) async {
    final bool? changed = await Navigator.of(context).push<bool>(
      AdheralyPageRoute<bool>(
        builder: (BuildContext context) => DoseDetailsScreen(
          doseEventId: dose.id,
          repository: widget.repository,
        ),
      ),
    );
    if (changed == true && mounted) {
      _reloadWithState();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.strings.text('todayDoses'))),
      body: FutureBuilder<List<DoseRecord>>(
        future: _doses,
        builder: (
          BuildContext context,
          AsyncSnapshot<List<DoseRecord>> snapshot,
        ) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _TodayError(onRetry: _reloadWithState);
          }
          final List<DoseRecord> doses = snapshot.data ?? <DoseRecord>[];
          return TodayDosesContent(
            doses: doses,
            onRefresh: _refresh,
            onOpenDose: _openDose,
          );
        },
      ),
    );
  }
}

class TodayDosesContent extends StatelessWidget {
  const TodayDosesContent({
    required this.doses,
    required this.onRefresh,
    required this.onOpenDose,
    super.key,
  });

  final List<DoseRecord> doses;
  final RefreshCallback onRefresh;
  final ValueChanged<DoseRecord> onOpenDose;

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final Map<_DoseViewStatus, int> counts = <_DoseViewStatus, int>{
      for (final _DoseViewStatus status in _DoseViewStatus.values) status: 0,
    };
    for (final DoseRecord dose in doses) {
      final _DoseViewStatus status = _statusFor(dose, now);
      counts[status] = (counts[status] ?? 0) + 1;
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          32 + MediaQuery.paddingOf(context).bottom,
        ),
        children: <Widget>[
          Text(
            _formatDate(context, now),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          _StatusSummary(counts: counts),
          const SizedBox(height: 20),
          if (doses.isEmpty)
            const _EmptyToday()
          else
            ...doses.map((DoseRecord dose) {
              final _DoseViewStatus status = _statusFor(dose, now);
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _DoseCard(
                  dose: dose,
                  status: status,
                  onOpen: () => onOpenDose(dose),
                ),
              );
            }),
        ],
      ),
    );
  }

  static _DoseViewStatus _statusFor(DoseRecord dose, DateTime now) {
    if (dose.status == DoseStatus.taken) {
      return _DoseViewStatus.taken;
    }
    if (dose.status == DoseStatus.missed) {
      return _DoseViewStatus.missed;
    }
    if (dose.effectiveDueLocal.isAfter(now)) {
      return _DoseViewStatus.upcoming;
    }
    return _DoseViewStatus.due;
  }

  static String _formatDate(BuildContext context, DateTime date) {
    final String month = date.month.toString().padLeft(2, '0');
    final String day = date.day.toString().padLeft(2, '0');
    return '${context.strings.text('today')} • ${date.year}/$month/$day';
  }
}

class _StatusSummary extends StatelessWidget {
  const _StatusSummary({required this.counts});

  final Map<_DoseViewStatus, int> counts;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: _DoseViewStatus.values.map((_DoseViewStatus status) {
        final _StatusStyle style = _styleFor(context, status);
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: style.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: <Widget>[
                Icon(style.icon, size: 18, color: style.foreground),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${style.label}: ${counts[status] ?? 0}',
                    style: TextStyle(
                      color: style.foreground,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(growable: false),
    );
  }
}

class _DoseCard extends StatelessWidget {
  const _DoseCard({
    required this.dose,
    required this.status,
    required this.onOpen,
  });

  final DoseRecord dose;
  final _DoseViewStatus status;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final _StatusStyle style = _styleFor(context, status);
    final bool useStackedLayout =
        MediaQuery.textScalerOf(context).scale(16) >= 24;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final String medicineName = isArabic ? dose.tradeNameAr : dose.tradeNameEn;
    final DateTime displayTime = dose.status == DoseStatus.pending
        ? dose.effectiveDueLocal
        : dose.scheduledForLocal;
    final String time = _formatTime(context, displayTime);
    final String semanticLabel = <String>[
      medicineName,
      if (dose.dose.isNotEmpty) dose.dose,
      time,
      style.label,
    ].join(isArabic ? '، ' : ', ');
    return Semantics(
      button: true,
      label: semanticLabel,
      child: ExcludeSemantics(
        child: Card(
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _DoseMedicineHeader(
                    medicineName: medicineName,
                    dose: dose.dose,
                    imageFile: dose.imageFile,
                    userImagePath: dose.userImagePath,
                    style: style,
                    stacked: useStackedLayout,
                  ),
                  const SizedBox(height: 14),
                  _DoseTimeStatus(
                    time: time,
                    style: style,
                    stacked: useStackedLayout,
                  ),
                  if (status == _DoseViewStatus.due ||
                      status == _DoseViewStatus.upcoming) ...<Widget>[
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: onOpen,
                        child: useStackedLayout
                            ? Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  const Icon(Icons.open_in_new_outlined),
                                  const SizedBox(height: 6),
                                  Text(
                                    context.strings.text('viewDoseDetails'),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  const Icon(Icons.open_in_new_outlined),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      context.strings.text('viewDoseDetails'),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ],
                  if (status == _DoseViewStatus.missed) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(
                      context.strings.text('missedDoseAdvice'),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _formatTime(BuildContext context, DateTime value) {
    return TimeOfDay.fromDateTime(value).format(context);
  }
}

class _DoseMedicineHeader extends StatelessWidget {
  const _DoseMedicineHeader({
    required this.medicineName,
    required this.dose,
    required this.imageFile,
    required this.userImagePath,
    required this.style,
    required this.stacked,
  });

  final String medicineName;
  final String dose;
  final String imageFile;
  final String? userImagePath;
  final _StatusStyle style;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final Widget icon = Container(
      width: 48,
      height: 48,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: MedicationImage(
        imageFile: imageFile,
        userImagePath: userImagePath,
        excludeFromSemantics: true,
        placeholderBuilder: (_) => Icon(
          Icons.medication_outlined,
          color: style.foreground,
        ),
      ),
    );
    final Widget details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          medicineName,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        if (dose.isNotEmpty) ...<Widget>[
          const SizedBox(height: 3),
          Text(
            dose,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ],
      ],
    );
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[icon, const SizedBox(height: 12), details],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        icon,
        const SizedBox(width: 12),
        Expanded(child: details),
      ],
    );
  }
}

class _DoseTimeStatus extends StatelessWidget {
  const _DoseTimeStatus({
    required this.time,
    required this.style,
    required this.stacked,
  });

  final String time;
  final _StatusStyle style;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final Widget timeLabel = Text(
      time,
      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
    );
    final Widget statusLabel = Row(
      mainAxisSize: stacked ? MainAxisSize.max : MainAxisSize.min,
      children: <Widget>[
        Icon(style.icon, size: 18, color: style.foreground),
        const SizedBox(width: 6),
        if (stacked)
          Expanded(
            child: Text(
              style.label,
              style: TextStyle(
                color: style.foreground,
                fontWeight: FontWeight.w700,
              ),
            ),
          )
        else
          Text(
            style.label,
            style: TextStyle(
              color: style.foreground,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    );
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          timeLabel,
          const SizedBox(height: 8),
          statusLabel,
        ],
      );
    }
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[timeLabel, statusLabel],
    );
  }
}

class _EmptyToday extends StatelessWidget {
  const _EmptyToday();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 70, horizontal: 24),
      child: Column(
        children: <Widget>[
          const Icon(Icons.event_available_outlined, size: 64),
          const SizedBox(height: 16),
          Text(
            context.strings.text('noScheduledDosesToday'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _TodayError extends StatelessWidget {
  const _TodayError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(context.strings.text('todayLoadError')),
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

enum _DoseViewStatus { upcoming, due, taken, missed }

class _StatusStyle {
  const _StatusStyle({
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
  });

  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;
}

_StatusStyle _styleFor(BuildContext context, _DoseViewStatus status) {
  return switch (status) {
    _DoseViewStatus.upcoming => _StatusStyle(
        label: context.strings.text('upcoming'),
        icon: Icons.schedule_outlined,
        background: context.statusColors.infoContainer,
        foreground: context.statusColors.onInfoContainer,
      ),
    _DoseViewStatus.due => _StatusStyle(
        label: context.strings.text('due'),
        icon: Icons.notifications_active_outlined,
        background: context.statusColors.warningContainer,
        foreground: context.statusColors.onWarningContainer,
      ),
    _DoseViewStatus.taken => _StatusStyle(
        label: context.strings.text('taken'),
        icon: Icons.check_circle_outline,
        background: context.statusColors.successContainer,
        foreground: context.statusColors.onSuccessContainer,
      ),
    _DoseViewStatus.missed => _StatusStyle(
        label: context.strings.text('missed'),
        icon: Icons.error_outline,
        background: context.statusColors.dangerContainer,
        foreground: context.statusColors.onDangerContainer,
      ),
  };
}
