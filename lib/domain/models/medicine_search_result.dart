import 'medicine_catalog_item.dart';
import 'medicine_group.dart';

class MedicineSearchResult {
  const MedicineSearchResult({
    required this.medicine,
    required this.group,
  });

  final MedicineCatalogItem medicine;
  final MedicineGroup group;
}
