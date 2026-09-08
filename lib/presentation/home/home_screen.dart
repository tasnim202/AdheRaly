import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/adhera_brand.dart';
import '../../app/app_theme.dart';
import '../../data/repositories/catalog_repository.dart';
import '../../data/repositories/dose_event_repository.dart';
import '../../data/repositories/manual_medication_repository.dart';
import '../../data/repositories/profile_repository.dart';
import '../../domain/models/dose_record.dart';
import '../../domain/models/medicine_group.dart';
import '../../domain/models/patient_profile.dart';
import '../../domain/models/weekly_adherence.dart';
import '../../data/repositories/weekly_adherence_repository.dart';
import '../../l10n/app_strings.dart';
import '../catalog/catalog_medicines_screen.dart';
import '../medication/add_medication_screen.dart';
import '../profile/profile_settings_screen.dart';
import '../today/dose_details_screen.dart';
import '../widgets/adheraly_page_route.dart';
import '../widgets/medication_image.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    required this.repository,
    required this.profile,
    required this.profileRepository,
    required this.onProfileChanged,
    required this.refreshListenable,
    super.key,
  });

  final CatalogRepository repository;
  final PatientProfile profile;
  final ProfileRepository profileRepository;
  final Future<void> Function() onProfileChanged;
  final Listenable refreshListenable;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final DoseEventRepository _doseRepository;
  late Future<List<MedicineGroup>> _groups;
  late Future<List<WeeklyAdherenceDay>> _weeklyProgress;
  late Future<List<DoseRecord>> _todayDoses;
  int? _openingDoseEventId;
  Timer? _clockTimer;
  DateTime _lastClockDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _doseRepository = DoseEventRepository();
    _groups = widget.repository.listGroups();
    _weeklyProgress =
        WeeklyAdherenceRepository().loadCurrentWeek(DateTime.now());
    _todayDoses = _doseRepository.prepareToday(DateTime.now());
    widget.refreshListenable.addListener(_handleExternalRefresh);
    _clockTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _handleClockTick(),
    );
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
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
      _reload();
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
      _reload();
    } else {
      // Rebuild status chips as an upcoming dose becomes due.
      setState(() {});
    }
  }

  bool _sameLocalDate(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  Future<void> _openDoseDetails(int doseEventId) async {
    if (!mounted || _openingDoseEventId == doseEventId) {
      return;
    }
    _openingDoseEventId = doseEventId;
    try {
      final bool? saved = await Navigator.of(context).push<bool>(
        AdheralyPageRoute<bool>(
          builder: (BuildContext context) => DoseDetailsScreen(
            doseEventId: doseEventId,
            repository: _doseRepository,
          ),
        ),
      );
      if (saved == true && mounted) {
        _reloadDoseData();
      }
    } finally {
      _openingDoseEventId = null;
    }
  }

  void _reload() {
    setState(() {
      _groups = widget.repository.listGroups();
      _weeklyProgress =
          WeeklyAdherenceRepository().loadCurrentWeek(DateTime.now());
      _todayDoses = _doseRepository.prepareToday(DateTime.now());
    });
  }

  void _reloadDoseData() {
    if (mounted) {
      setState(() {
        _weeklyProgress =
            WeeklyAdherenceRepository().loadCurrentWeek(DateTime.now());
        _todayDoses = _doseRepository.prepareToday(DateTime.now());
      });
    }
  }

  Future<void> _openGroup(MedicineGroup group) async {
    if (group.id != 'other_user_medicines') {
      final bool? saved = await Navigator.of(context).push<bool>(
        AdheralyPageRoute<bool>(
          builder: (BuildContext context) => CatalogMedicinesScreen(
            group: group,
            repository: widget.repository,
          ),
        ),
      );
      if (saved == true && mounted) {
        _reloadDoseData();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.strings.text('savedMedicineSchedule')),
          ),
        );
      }
      return;
    }
    final bool? saved = await Navigator.of(context).push<bool>(
      AdheralyPageRoute<bool>(
        builder: (BuildContext context) {
          return AddMedicationScreen(
            group: group,
            repository: ManualMedicationRepository(),
          );
        },
      ),
    );
    if (saved == true && mounted) {
      _reloadDoseData();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.strings.text('savedMedicineSchedule'))),
      );
    }
  }

  Future<void> _openProfile() async {
    await Navigator.of(context).push<void>(
      AdheralyPageRoute<void>(
        builder: (BuildContext context) => ProfileSettingsScreen(
          repository: widget.profileRepository,
          initialProfile: widget.profile,
          onProfileChanged: widget.onProfileChanged,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Scaffold(
      appBar: AppBar(
        title: const AdheraWordmark(compact: true),
        centerTitle: false,
        actions: <Widget>[
          IconButton(
            onPressed: _openProfile,
            tooltip: strings.text('profileTitle'),
            icon: const Icon(Icons.person_outline_rounded),
          ),
        ],
      ),
      body: AdheraBackground(
        child: SafeArea(
          child: FutureBuilder<List<MedicineGroup>>(
            future: _groups,
            builder: (
              BuildContext context,
              AsyncSnapshot<List<MedicineGroup>> snapshot,
            ) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return _GroupsError(onRetry: _reload);
              }
              return _GroupsList(
                groups: snapshot.data ?? <MedicineGroup>[],
                onGroupSelected: _openGroup,
                todayDoses: _todayDoses,
                onOpenDose: (DoseRecord dose) => _openDoseDetails(dose.id),
                weeklyProgress: _weeklyProgress,
                profileName: widget.profile.displayName,
              );
            },
          ),
        ),
      ),
    );
  }
}

class _GroupsList extends StatelessWidget {
  const _GroupsList({
    required this.groups,
    required this.onGroupSelected,
    required this.todayDoses,
    required this.onOpenDose,
    required this.weeklyProgress,
    required this.profileName,
  });

  final List<MedicineGroup> groups;
  final ValueChanged<MedicineGroup> onGroupSelected;
  final Future<List<DoseRecord>> todayDoses;
  final ValueChanged<DoseRecord> onOpenDose;
  final Future<List<WeeklyAdherenceDay>> weeklyProgress;
  final String profileName;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: <Widget>[
        Text(
          context.strings.text(
            'welcomeName',
            <String, String>{'name': profileName},
          ),
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 6),
        Text(
          context.strings.text('homeSubtitle'),
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 12),
        DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.favorite_rounded,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    context.strings.text('brandTagline'),
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        _WeeklyAdherenceCard(progress: weeklyProgress),
        const SizedBox(height: 24),
        Text(
          context.strings.text('dosesForToday'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        _TodayDosesPreview(
          doses: todayDoses,
          onOpenDose: onOpenDose,
        ),
        const SizedBox(height: 24),
        Text(
          context.strings.text('medicationGroups'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          context.strings.text('medicationGroupsSubtitle'),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 14),
        ...groups.map(
          (MedicineGroup group) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _GroupCard(
              group: group,
              onTap: () => onGroupSelected(group),
            ),
          ),
        ),
      ],
    );
  }
}

class _TodayDosesPreview extends StatelessWidget {
  const _TodayDosesPreview({
    required this.doses,
    required this.onOpenDose,
  });

  final Future<List<DoseRecord>> doses;
  final ValueChanged<DoseRecord> onOpenDose;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<DoseRecord>>(
      future: doses,
      builder: (
        BuildContext context,
        AsyncSnapshot<List<DoseRecord>> snapshot,
      ) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox(
            height: 88,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(context.strings.text('todayLoadError')),
            ),
          );
        }
        final List<DoseRecord> items = snapshot.data ?? const <DoseRecord>[];
        if (items.isEmpty) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.event_available_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      context.strings.text('noScheduledDosesToday'),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        return Column(
          children: items.map((DoseRecord dose) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _HomeDoseCard(
                dose: dose,
                onTap: () => onOpenDose(dose),
              ),
            );
          }).toList(growable: false),
        );
      },
    );
  }
}

class _HomeDoseCard extends StatelessWidget {
  const _HomeDoseCard({required this.dose, required this.onTap});

  final DoseRecord dose;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final String name = isArabic ? dose.tradeNameAr : dose.tradeNameEn;
    final _HomeDoseStyle style = _homeDoseStyle(context, dose);
    return Card(
      key: ValueKey<String>('home-today-dose-${dose.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: style.background,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: MedicationImage(
                  imageFile: dose.imageFile,
                  userImagePath: dose.userImagePath,
                  excludeFromSemantics: true,
                  placeholderBuilder: (_) => Icon(
                    Icons.medication_outlined,
                    color: style.foreground,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (dose.dose.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        dose.dose,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(Icons.schedule_outlined, size: 17),
                            const SizedBox(width: 5),
                            Text(
                              TimeOfDay.fromDateTime(
                                dose.status == DoseStatus.pending
                                    ? dose.effectiveDueLocal
                                    : dose.scheduledForLocal,
                              )
                                  .format(context),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: style.background,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                style.icon,
                                size: 16,
                                color: style.foreground,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                style.label,
                                style: TextStyle(
                                  color: style.foreground,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeDoseStyle {
  const _HomeDoseStyle({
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

_HomeDoseStyle _homeDoseStyle(BuildContext context, DoseRecord dose) {
  if (dose.status == DoseStatus.taken) {
    return _HomeDoseStyle(
      label: context.strings.text('taken'),
      icon: Icons.check_circle_outline,
      background: context.statusColors.successContainer,
      foreground: context.statusColors.onSuccessContainer,
    );
  }
  if (dose.status == DoseStatus.missed) {
    return _HomeDoseStyle(
      label: context.strings.text('missed'),
      icon: Icons.error_outline,
      background: context.statusColors.dangerContainer,
      foreground: context.statusColors.onDangerContainer,
    );
  }
  if (dose.effectiveDueLocal.isAfter(DateTime.now())) {
    return _HomeDoseStyle(
      label: context.strings.text('upcoming'),
      icon: Icons.schedule_outlined,
      background: context.statusColors.infoContainer,
      foreground: context.statusColors.onInfoContainer,
    );
  }
  return _HomeDoseStyle(
    label: context.strings.text('due'),
    icon: Icons.notifications_active_outlined,
    background: context.statusColors.warningContainer,
    foreground: context.statusColors.onWarningContainer,
  );
}

class _WeeklyAdherenceCard extends StatelessWidget {
  const _WeeklyAdherenceCard({required this.progress});

  final Future<List<WeeklyAdherenceDay>> progress;

  Color _colorFor(BuildContext context, WeeklyAdherenceStatus status) {
    final AppStatusColors colors = context.statusColors;
    return switch (status) {
      WeeklyAdherenceStatus.complete => colors.success,
      WeeklyAdherenceStatus.partial => colors.warning,
      WeeklyAdherenceStatus.missed => colors.danger,
      WeeklyAdherenceStatus.noDoses => Theme.of(context).colorScheme.outline,
      WeeklyAdherenceStatus.scheduled => Theme.of(context).colorScheme.outline,
    };
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final DateTime now = DateTime.now();
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        child: FutureBuilder<List<WeeklyAdherenceDay>>(
          future: progress,
          builder: (
            BuildContext context,
            AsyncSnapshot<List<WeeklyAdherenceDay>> snapshot,
          ) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const SizedBox(
                height: 108,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasError || snapshot.data == null) {
              return Text(strings.text('weeklyProgressUnavailable'));
            }
            final List<WeeklyAdherenceDay> days = snapshot.data!;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  strings.text('weeklyProgressTitle'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: days.map((WeeklyAdherenceDay day) {
                    final WeeklyAdherenceStatus status = day.statusAt(now);
                    final Color color = _colorFor(context, status);
                    final String dayName = _weekdayName(
                      context,
                      day.date,
                      isArabic,
                    );
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Semantics(
                          label:
                              '$dayName ${day.date.day}: ${_statusLabel(strings, status)}',
                          child: Column(
                            children: <Widget>[
                              Text(
                                dayName,
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                              const SizedBox(height: 4),
                              Container(
                                width: double.infinity,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: color, width: 1.5),
                                ),
                                child: Center(
                                  child: Text(
                                    '${day.date.day}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(
                                          color: color,
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(growable: false),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: <Widget>[
                    _LegendDot(
                      color: context.statusColors.success,
                      label: strings.text('progressComplete'),
                    ),
                    _LegendDot(
                      color: context.statusColors.warning,
                      label: strings.text('progressPartial'),
                    ),
                    _LegendDot(
                      color: context.statusColors.danger,
                      label: strings.text('progressMissed'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  String _statusLabel(AppStrings strings, WeeklyAdherenceStatus status) {
    return switch (status) {
      WeeklyAdherenceStatus.complete => strings.text('progressComplete'),
      WeeklyAdherenceStatus.partial => strings.text('progressPartial'),
      WeeklyAdherenceStatus.missed => strings.text('progressMissed'),
      WeeklyAdherenceStatus.noDoses => strings.text('progressNoDose'),
      WeeklyAdherenceStatus.scheduled => strings.text('progressScheduled'),
    };
  }

  String _weekdayName(BuildContext context, DateTime date, bool isArabic) {
    const List<String> en = <String>[
      'Sun',
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat'
    ];
    const List<String> ar = <String>[
      'أحد',
      'اثن',
      'ثلا',
      'أرب',
      'خمي',
      'جمع',
      'سبت'
    ];
    return (isArabic ? ar : en)[date.weekday % 7];
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.group, required this.onTap});

  final MedicineGroup group;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final String primaryName = isArabic ? group.nameAr : group.nameEn;
    final String? secondaryName = isArabic ? group.nameEn : null;
    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      child: Semantics(
        button: true,
        label: secondaryName == null
            ? primaryName
            : '$primaryName، $secondaryName',
        child: ExcludeSemantics(
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      _iconFor(group.id),
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          primaryName,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (secondaryName != null) ...<Widget>[
                          const SizedBox(height: 3),
                          Text(
                            secondaryName,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(
                    isArabic ? Icons.chevron_left : Icons.chevron_right,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  IconData _iconFor(String id) {
    return switch (id) {
      'antihypertensives' => Icons.monitor_heart_outlined,
      'antidiabetics' => Icons.water_drop_outlined,
      'cardiovascular' => Icons.favorite_outline,
      'lipid_lowering' => Icons.bloodtype_outlined,
      'renal' => Icons.health_and_safety_outlined,
      'antithrombotics' => Icons.medication_outlined,
      'other_user_medicines' => Icons.add_circle_outline,
      _ => Icons.medical_services_outlined,
    };
  }
}

class _GroupsError extends StatelessWidget {
  const _GroupsError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(context.strings.text('groupsLoadError')),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: onRetry,
              child: Text(context.strings.text('reload')),
            ),
          ],
        ),
      ),
    );
  }
}
