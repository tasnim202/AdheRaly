import 'package:flutter/material.dart';

import '../../data/repositories/catalog_repository.dart';
import '../../data/repositories/manual_medication_repository.dart';
import '../../data/repositories/treatment_repository.dart';
import '../../domain/models/medicine_group.dart';
import '../../domain/models/medicine_search_result.dart';
import '../../l10n/app_strings.dart';
import '../catalog/catalog_medicines_screen.dart';
import '../catalog/medicine_search_screen.dart';
import '../catalog/medicine_details_screen.dart';
import '../medication/add_medication_screen.dart';
import '../widgets/adheraly_page_route.dart';

class SelectMedicationGroupScreen extends StatefulWidget {
  const SelectMedicationGroupScreen({
    required this.repository,
    super.key,
  });

  final CatalogRepository repository;

  @override
  State<SelectMedicationGroupScreen> createState() =>
      _SelectMedicationGroupScreenState();
}

class _SelectMedicationGroupScreenState
    extends State<SelectMedicationGroupScreen> {
  late Future<List<MedicineGroup>> _groups;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _groups = widget.repository.listGroups();
  }

  Future<void> _selectMedicine(MedicineSearchResult result) async {
    final bool? saved = await Navigator.of(context).push<bool>(
      AdheralyPageRoute<bool>(
        builder: (BuildContext context) => MedicineDetailsScreen(
          medicine: result.medicine,
          group: result.group,
          catalogRepository: widget.repository,
          treatmentRepository: TreatmentRepository(),
          onImageChanged: () {},
        ),
      ),
    );
    if (saved == true && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _selectGroup(MedicineGroup group) async {
    final bool? saved;
    if (group.id == ManualMedicationRepository.userMedicinesGroupId) {
      saved = await Navigator.of(context).push<bool>(
        AdheralyPageRoute<bool>(
          builder: (BuildContext context) => AddMedicationScreen(
            group: group,
            repository: ManualMedicationRepository(),
          ),
        ),
      );
    } else {
      saved = await Navigator.of(context).push<bool>(
        AdheralyPageRoute<bool>(
          builder: (BuildContext context) => CatalogMedicinesScreen(
            group: group,
            repository: widget.repository,
          ),
        ),
      );
    }
    if (saved == true && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Scaffold(
      appBar: AppBar(title: Text(strings.text('chooseMedicationGroup'))),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: MedicineAutocompleteField(
              key: const Key('treatmentMedicineAutocomplete'),
              repository: widget.repository,
              onSelected: _selectMedicine,
            ),
          ),
          Expanded(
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
                  return Center(
                    child: FilledButton.icon(
                      onPressed: () => setState(_load),
                      icon: const Icon(Icons.refresh),
                      label: Text(strings.text('reload')),
                    ),
                  );
                }
                final List<MedicineGroup> groups =
                    snapshot.data ?? <MedicineGroup>[];
                return ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    16,
                    20,
                    32 + MediaQuery.paddingOf(context).bottom,
                  ),
                  itemCount: groups.length,
                  separatorBuilder: (BuildContext context, int index) {
                    return const SizedBox(height: 10);
                  },
                  itemBuilder: (BuildContext context, int index) {
                    final MedicineGroup group = groups[index];
                    return Card(
                      elevation: 0,
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        leading: CircleAvatar(
                          child: Icon(_iconFor(group.id)),
                        ),
                        title: Text(
                          isArabic ? group.nameAr : group.nameEn,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: group.id ==
                                ManualMedicationRepository.userMedicinesGroupId
                            ? Text(strings.text('manualGroupSubtitle'))
                            : (isArabic ? Text(group.nameEn) : null),
                        trailing: Icon(
                          Directionality.of(context) == TextDirection.rtl
                              ? Icons.chevron_left
                              : Icons.chevron_right,
                        ),
                        onTap: () => _selectGroup(group),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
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
