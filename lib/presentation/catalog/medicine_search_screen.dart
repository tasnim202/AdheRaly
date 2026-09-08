import 'package:flutter/material.dart';

import '../../data/catalog/search_normalizer.dart';
import '../../data/repositories/catalog_repository.dart';
import '../../data/repositories/treatment_repository.dart';
import '../../domain/models/medicine_catalog_item.dart';
import '../../domain/models/medicine_search_result.dart';
import '../../l10n/app_strings.dart';
import '../widgets/adheraly_page_route.dart';
import 'medicine_details_screen.dart';

class MedicineSearchScreen extends StatefulWidget {
  const MedicineSearchScreen({
    required this.repository,
    super.key,
  });

  final CatalogRepository repository;

  @override
  State<MedicineSearchScreen> createState() => _MedicineSearchScreenState();
}

class _MedicineSearchScreenState extends State<MedicineSearchScreen> {
  Future<void> _openDetails(MedicineSearchResult result) async {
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

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Scaffold(
      appBar: AppBar(title: Text(strings.text('searchAllMedicines'))),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Align(
            alignment: Alignment.topCenter,
            child: MedicineAutocompleteField(
              repository: widget.repository,
              onSelected: _openDetails,
              autofocus: true,
            ),
          ),
        ),
      ),
    );
  }
}

class MedicineAutocompleteField extends StatefulWidget {
  const MedicineAutocompleteField({
    required this.repository,
    required this.onSelected,
    this.autofocus = false,
    super.key,
  });

  final CatalogRepository repository;
  final ValueChanged<MedicineSearchResult> onSelected;
  final bool autofocus;

  @override
  State<MedicineAutocompleteField> createState() =>
      _MedicineAutocompleteFieldState();
}

class _MedicineAutocompleteFieldState extends State<MedicineAutocompleteField> {
  late Future<List<MedicineSearchResult>> _catalog;

  @override
  void initState() {
    super.initState();
    _catalog = widget.repository.listCatalogMedicines();
  }

  void _reload() {
    setState(() {
      _catalog = widget.repository.listCatalogMedicines();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MedicineSearchResult>>(
      future: _catalog,
      builder: (
        BuildContext context,
        AsyncSnapshot<List<MedicineSearchResult>> snapshot,
      ) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const LinearProgressIndicator();
        }
        if (snapshot.hasError) {
          return OutlinedButton.icon(
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(context.strings.text('reload')),
          );
        }
        final List<MedicineSearchResult> catalog =
            snapshot.data ?? const <MedicineSearchResult>[];
        return Autocomplete<MedicineSearchResult>(
          displayStringForOption: (MedicineSearchResult result) {
            final bool isArabic =
                Localizations.localeOf(context).languageCode == 'ar';
            return isArabic
                ? result.medicine.tradeNameAr
                : result.medicine.tradeNameEn;
          },
          optionsBuilder: (TextEditingValue value) {
            final String query = value.text.trim();
            if (query.isEmpty) {
              return const <MedicineSearchResult>[];
            }
            final String arabicQuery = normalizeArabicSearch(query);
            final String englishQuery = normalizeEnglishSearch(query);
            final List<_RankedMedicineSuggestion> matches = catalog
                .map((MedicineSearchResult result) {
                  final MedicineCatalogItem medicine = result.medicine;
                  final List<_SearchNameCandidate> names =
                      <_SearchNameCandidate>[
                    _SearchNameCandidate(
                      name: normalizeArabicSearch(medicine.tradeNameAr),
                      query: arabicQuery,
                      isTradeName: true,
                    ),
                    _SearchNameCandidate(
                      name: normalizeEnglishSearch(medicine.tradeNameEn),
                      query: englishQuery,
                      isTradeName: true,
                    ),
                    _SearchNameCandidate(
                      name: normalizeArabicSearch(medicine.scientificNameAr),
                      query: arabicQuery,
                      isTradeName: false,
                    ),
                    _SearchNameCandidate(
                      name: normalizeEnglishSearch(medicine.scientificNameEn),
                      query: englishQuery,
                      isTradeName: false,
                    ),
                  ];
                  _RankedMedicineSuggestion? bestMatch;
                  for (final _SearchNameCandidate candidate in names) {
                    final int prefixRank = prefixSearchRank(
                      candidate.name,
                      candidate.query,
                    );
                    if (prefixRank < 0) {
                      continue;
                    }
                    final int rank =
                        (prefixRank * 2) + (candidate.isTradeName ? 0 : 1);
                    final _RankedMedicineSuggestion current =
                        _RankedMedicineSuggestion(
                      result: result,
                      rank: rank,
                      matchedName: candidate.name,
                    );
                    if (bestMatch == null || current.isBetterThan(bestMatch)) {
                      bestMatch = current;
                    }
                  }
                  return bestMatch;
                })
                .whereType<_RankedMedicineSuggestion>()
                .toList(growable: false)
              ..sort(_compareRankedSuggestions);
            return matches
                .take(12)
                .map((_RankedMedicineSuggestion match) => match.result);
          },
          onSelected: widget.onSelected,
          fieldViewBuilder: (
            BuildContext context,
            TextEditingController controller,
            FocusNode focusNode,
            VoidCallback onFieldSubmitted,
          ) {
            return ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (
                BuildContext context,
                TextEditingValue value,
                Widget? child,
              ) {
                return SearchBar(
                  key: const Key('medicineAutocompleteField'),
                  controller: controller,
                  focusNode: focusNode,
                  autoFocus: widget.autofocus,
                  leading: const Icon(Icons.search_rounded),
                  hintText: context.strings.text('medicineSearchHint'),
                  trailing: <Widget>[
                    if (value.text.isNotEmpty)
                      IconButton(
                        onPressed: controller.clear,
                        tooltip: context.strings.text('clearSearch'),
                        icon: const Icon(Icons.close_rounded),
                      ),
                  ],
                  onSubmitted: (_) => onFieldSubmitted(),
                );
              },
            );
          },
          optionsViewBuilder: (
            BuildContext context,
            AutocompleteOnSelected<MedicineSearchResult> onSelected,
            Iterable<MedicineSearchResult> options,
          ) {
            final List<MedicineSearchResult> suggestions = options.toList();
            return Align(
              alignment: AlignmentDirectional.topStart,
              child: Material(
                elevation: 8,
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width - 40,
                    maxHeight: 420,
                  ),
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    shrinkWrap: true,
                    itemCount: suggestions.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (BuildContext context, int index) {
                      final MedicineSearchResult result = suggestions[index];
                      return _MedicineSuggestionTile(
                        result: result,
                        highlighted:
                            AutocompleteHighlightedOption.of(context) == index,
                        onTap: () => onSelected(result),
                      );
                    },
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _SearchNameCandidate {
  const _SearchNameCandidate({
    required this.name,
    required this.query,
    required this.isTradeName,
  });

  final String name;
  final String query;
  final bool isTradeName;
}

class _RankedMedicineSuggestion {
  const _RankedMedicineSuggestion({
    required this.result,
    required this.rank,
    required this.matchedName,
  });

  final MedicineSearchResult result;
  final int rank;
  final String matchedName;

  bool isBetterThan(_RankedMedicineSuggestion other) {
    if (rank != other.rank) {
      return rank < other.rank;
    }
    return matchedName.compareTo(other.matchedName) < 0;
  }
}

int _compareRankedSuggestions(
  _RankedMedicineSuggestion left,
  _RankedMedicineSuggestion right,
) {
  final int rankComparison = left.rank.compareTo(right.rank);
  if (rankComparison != 0) {
    return rankComparison;
  }
  final int nameComparison = left.matchedName.compareTo(right.matchedName);
  if (nameComparison != 0) {
    return nameComparison;
  }
  return left.result.medicine.tradeNameEn.compareTo(
    right.result.medicine.tradeNameEn,
  );
}

class _MedicineSuggestionTile extends StatelessWidget {
  const _MedicineSuggestionTile({
    required this.result,
    required this.highlighted,
    required this.onTap,
  });

  final MedicineSearchResult result;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final MedicineCatalogItem medicine = result.medicine;
    return ListTile(
      selected: highlighted,
      leading: const Icon(Icons.medication_outlined),
      title: Text(
        isArabic ? medicine.tradeNameAr : medicine.tradeNameEn,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: Text(
        isArabic ? medicine.scientificNameAr : medicine.scientificNameEn,
      ),
      onTap: onTap,
    );
  }
}
