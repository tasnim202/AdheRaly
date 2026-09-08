import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/repositories/catalog_repository.dart';
import '../../data/repositories/treatment_repository.dart';
import '../../domain/models/treatment_summary.dart';
import '../../l10n/app_strings.dart';
import '../../notifications/medication_notification_scheduler.dart';
import '../widgets/adheraly_page_route.dart';
import '../widgets/medication_image.dart';
import 'edit_treatment_screen.dart';
import 'select_medication_group_screen.dart';

class MyTreatmentsScreen extends StatefulWidget {
  const MyTreatmentsScreen({
    required this.repository,
    required this.refreshListenable,
    super.key,
  });

  final TreatmentRepository repository;
  final Listenable refreshListenable;

  @override
  State<MyTreatmentsScreen> createState() => _MyTreatmentsScreenState();
}

class _MyTreatmentsScreenState extends State<MyTreatmentsScreen> {
  late Future<List<TreatmentSummary>> _treatments;
  Timer? _dayTimer;
  DateTime _lastVisibleDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _reload();
    widget.refreshListenable.addListener(_handleExternalRefresh);
    _dayTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _handleDayTick(),
    );
  }

  @override
  void didUpdateWidget(covariant MyTreatmentsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.refreshListenable, widget.refreshListenable)) {
      oldWidget.refreshListenable.removeListener(_handleExternalRefresh);
      widget.refreshListenable.addListener(_handleExternalRefresh);
    }
  }

  @override
  void dispose() {
    widget.refreshListenable.removeListener(_handleExternalRefresh);
    _dayTimer?.cancel();
    super.dispose();
  }

  void _handleExternalRefresh() {
    if (mounted) {
      _reloadWithState();
    }
  }

  void _handleDayTick() {
    if (!mounted) {
      return;
    }
    final DateTime now = DateTime.now();
    final bool dayChanged = _lastVisibleDate.year != now.year ||
        _lastVisibleDate.month != now.month ||
        _lastVisibleDate.day != now.day;
    _lastVisibleDate = now;
    if (dayChanged) {
      _reloadWithState();
    }
  }

  void _reload() {
    _treatments = widget.repository.listAll();
  }

  void _reloadWithState() {
    setState(_reload);
  }

  Future<void> _addTreatment() async {
    final bool? saved = await Navigator.of(context).push<bool>(
      AdheralyPageRoute<bool>(
        builder: (BuildContext context) => SelectMedicationGroupScreen(
          repository: CatalogRepository(),
        ),
      ),
    );
    if (saved == true && mounted) {
      _reloadWithState();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.strings.text('savedMedicineSchedule'))),
      );
    }
  }

  Future<void> _edit(TreatmentSummary treatment) async {
    final bool? updated = await Navigator.of(context).push<bool>(
      AdheralyPageRoute<bool>(
        builder: (BuildContext context) {
          return EditTreatmentScreen(
            treatment: treatment,
            repository: widget.repository,
          );
        },
      ),
    );
    if (updated == true && mounted) {
      _reloadWithState();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.strings.text('treatmentUpdated'))),
      );
    }
  }

  Future<void> _delete(TreatmentSummary treatment) async {
    final AppStrings strings = context.strings;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final String medicineName =
        isArabic ? treatment.medicineNameAr : treatment.medicineNameEn;
    final bool confirmed = await showDialog<bool>(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: Text(strings.text('deleteTreatmentTitle')),
              content: Text(
                strings.text(
                  'deleteTreatmentBody',
                  <String, String>{'medicine': medicineName},
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(strings.text('cancel')),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: Text(strings.text('delete')),
                ),
              ],
            );
          },
        ) ??
        false;
    if (!confirmed || !mounted) {
      return;
    }
    try {
      await MedicationNotificationScheduler.instance
          .cancelTreatmentPlan(treatment.id);
      await widget.repository.delete(treatment.id);
      if (!mounted) {
        return;
      }
      _reloadWithState();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.strings.text('treatmentDeleted'))),
      );
    } on Object {
      try {
        await MedicationNotificationScheduler.instance.synchronizeIfPermitted();
      } on Object {
        // The next app resume can restore reminders if deletion failed.
      }
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.strings.text('deleteTreatmentFailed'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(strings.text('myTreatments')),
          bottom: TabBar(
            tabs: <Widget>[
              Tab(text: strings.text('active')),
              Tab(text: strings.text('ended')),
            ],
          ),
        ),
        body: FutureBuilder<List<TreatmentSummary>>(
          future: _treatments,
          builder: (
            BuildContext context,
            AsyncSnapshot<List<TreatmentSummary>> snapshot,
          ) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _TreatmentsError(onRetry: _reloadWithState);
            }
            final List<TreatmentSummary> all =
                snapshot.data ?? <TreatmentSummary>[];
            final List<TreatmentSummary> active = all
                .where((TreatmentSummary item) => item.isActive)
                .toList(growable: false);
            final List<TreatmentSummary> ended = all
                .where((TreatmentSummary item) => !item.isActive)
                .toList(growable: false);
            return TabBarView(
              children: <Widget>[
                _TreatmentList(
                  treatments: active,
                  emptyMessage: strings.text('noActiveTreatments'),
                  onEdit: _edit,
                  onDelete: _delete,
                  onRefresh: _refresh,
                ),
                _TreatmentList(
                  treatments: ended,
                  emptyMessage: strings.text('noEndedTreatments'),
                  onEdit: _edit,
                  onDelete: _delete,
                  onRefresh: _refresh,
                ),
              ],
            );
          },
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _addTreatment,
          icon: const Icon(Icons.add),
          label: Text(strings.text('addTreatment')),
        ),
      ),
    );
  }

  Future<void> _refresh() async {
    _reloadWithState();
    await _treatments;
  }
}

class _TreatmentList extends StatelessWidget {
  const _TreatmentList({
    required this.treatments,
    required this.emptyMessage,
    required this.onEdit,
    required this.onDelete,
    required this.onRefresh,
  });

  final List<TreatmentSummary> treatments;
  final String emptyMessage;
  final ValueChanged<TreatmentSummary> onEdit;
  final ValueChanged<TreatmentSummary> onDelete;
  final RefreshCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    if (treatments.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: <Widget>[
            const SizedBox(height: 120),
            const Icon(Icons.medication_outlined, size: 60),
            const SizedBox(height: 16),
            Text(emptyMessage, textAlign: TextAlign.center),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          104 + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: treatments.length,
        separatorBuilder: (BuildContext context, int index) {
          return const SizedBox(height: 12);
        },
        itemBuilder: (BuildContext context, int index) {
          final TreatmentSummary treatment = treatments[index];
          return _TreatmentCard(
            treatment: treatment,
            onEdit: () => onEdit(treatment),
            onDelete: () => onDelete(treatment),
          );
        },
      ),
    );
  }
}

class _TreatmentCard extends StatelessWidget {
  const _TreatmentCard({
    required this.treatment,
    required this.onEdit,
    required this.onDelete,
  });

  final TreatmentSummary treatment;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final String medicineName =
        isArabic ? treatment.medicineNameAr : treatment.medicineNameEn;
    final String scientificName =
        isArabic ? treatment.scientificNameAr : treatment.scientificNameEn;
    final String groupName =
        isArabic ? treatment.groupNameAr : treatment.groupNameEn;
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 56,
                  height: 56,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: MedicationImage(
                    imageFile: treatment.imageFile,
                    userImagePath: treatment.userImagePath,
                    excludeFromSemantics: true,
                    placeholderBuilder: (BuildContext context) => Icon(
                      Icons.medication_outlined,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    medicineName,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (String value) {
                    if (value == 'edit') {
                      onEdit();
                    } else if (value == 'delete') {
                      onDelete();
                    }
                  },
                  itemBuilder: (BuildContext context) {
                    return <PopupMenuEntry<String>>[
                      PopupMenuItem<String>(
                        value: 'edit',
                        child: Text(strings.text('edit')),
                      ),
                      PopupMenuItem<String>(
                        value: 'delete',
                        child: Text(strings.text('delete')),
                      ),
                    ];
                  },
                ),
              ],
            ),
            Text(
              scientificName == medicineName
                  ? '$groupName • ${treatment.dose}'
                  : '$scientificName • $groupName • ${treatment.dose}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 12),
            Text(
              strings.text(
                'dateRange',
                <String, String>{
                  'start': _formatDate(treatment.startDate),
                  'end': _formatDate(treatment.endDate),
                },
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: treatment.reminderMinutes.map((int minute) {
                return Chip(
                  avatar: const Icon(Icons.alarm, size: 17),
                  label: Text(_formatTime(context, minute)),
                );
              }).toList(growable: false),
            ),
          ],
        ),
      ),
    );
  }

  static String _formatDate(DateTime date) {
    final String month = date.month.toString().padLeft(2, '0');
    final String day = date.day.toString().padLeft(2, '0');
    return '${date.year}/$month/$day';
  }

  static String _formatTime(BuildContext context, int minute) {
    return TimeOfDay(hour: minute ~/ 60, minute: minute % 60).format(context);
  }
}

class _TreatmentsError extends StatelessWidget {
  const _TreatmentsError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(context.strings.text('treatmentsLoadError')),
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
