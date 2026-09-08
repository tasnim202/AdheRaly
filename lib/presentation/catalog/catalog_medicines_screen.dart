import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../data/repositories/catalog_repository.dart';
import '../../data/repositories/treatment_repository.dart';
import '../../domain/models/medicine_catalog_item.dart';
import '../../domain/models/medicine_group.dart';
import '../../l10n/app_strings.dart';
import '../support/request_medicine_screen.dart';
import '../widgets/adheraly_page_route.dart';
import '../widgets/medication_image.dart';
import 'medicine_details_screen.dart';

class CatalogMedicinesScreen extends StatefulWidget {
  const CatalogMedicinesScreen({
    required this.group,
    required this.repository,
    super.key,
  });

  final MedicineGroup group;
  final CatalogRepository repository;

  @override
  State<CatalogMedicinesScreen> createState() => _CatalogMedicinesScreenState();
}

class _CatalogMedicinesScreenState extends State<CatalogMedicinesScreen> {
  late Future<List<MedicineCatalogItem>> _medicines;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _medicines = widget.repository.listMedicinesByGroup(widget.group.id);
  }

  Future<void> _openDetails(MedicineCatalogItem medicine) async {
    final bool? saved = await Navigator.of(context).push<bool>(
      AdheralyPageRoute<bool>(
        builder: (BuildContext context) => MedicineDetailsScreen(
          medicine: medicine,
          group: widget.group,
          catalogRepository: widget.repository,
          treatmentRepository: TreatmentRepository(),
          onImageChanged: () {
            if (mounted) {
              setState(_load);
            }
          },
        ),
      ),
    );
    if (saved == true && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _requestMissingMedicine() async {
    await Navigator.of(context).push<void>(
      AdheralyPageRoute<void>(
        builder: (BuildContext context) => RequestMedicineScreen(
          group: widget.group,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final AppStrings strings = context.strings;
    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? widget.group.nameAr : widget.group.nameEn),
      ),
      body: FutureBuilder<List<MedicineCatalogItem>>(
        future: _medicines,
        builder: (
          BuildContext context,
          AsyncSnapshot<List<MedicineCatalogItem>> snapshot,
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
          final List<MedicineCatalogItem> medicines =
              snapshot.data ?? <MedicineCatalogItem>[];
          return ListView(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              32 + MediaQuery.paddingOf(context).bottom,
            ),
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.statusColors.warningContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.info_outline,
                      color: context.statusColors.onWarningContainer,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        strings.text('catalogWarning'),
                        style: TextStyle(
                          color: context.statusColors.onWarningContainer,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (medicines.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 48),
                  child: Center(child: Text(strings.text('noMedicines'))),
                )
              else
                ...medicines.map(
                  (MedicineCatalogItem medicine) => Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 10),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _openDetails(medicine),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Container(
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .primaryContainer,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: MedicationImage(
                                imageFile: medicine.imageFile,
                                userImagePath: medicine.userImagePath,
                                placeholderBuilder: (BuildContext context) {
                                  return Icon(
                                    Icons.medication_outlined,
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    isArabic
                                        ? medicine.tradeNameAr
                                        : medicine.tradeNameEn,
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    isArabic
                                        ? medicine.scientificNameAr
                                        : medicine.scientificNameEn,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${strings.text('strengths')}: '
                                    '${medicine.strengths.map((MedicineStrength item) => item.value).join(isArabic ? '، ' : ', ')}',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              isArabic
                                  ? Icons.chevron_left
                                  : Icons.chevron_right,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Card(
                elevation: 0,
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Icon(Icons.manage_search_outlined),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              strings.text('medicineNotFound'),
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(strings.text('requestMedicineCardBody')),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _requestMissingMedicine,
                        icon: const Icon(Icons.mail_outline),
                        label: Text(strings.text('requestMedicine')),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
