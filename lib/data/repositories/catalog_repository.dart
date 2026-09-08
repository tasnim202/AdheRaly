import 'package:sqflite/sqflite.dart';

import '../../domain/models/medicine_catalog_item.dart';
import '../../domain/models/medicine_group.dart';
import '../../domain/models/medicine_search_result.dart';
import '../catalog/search_normalizer.dart';
import '../database/app_database.dart';

class CatalogRepository {
  CatalogRepository({AppDatabase? appDatabase})
      : _appDatabase = appDatabase ?? AppDatabase.instance;

  final AppDatabase _appDatabase;

  Future<List<MedicineGroup>> listGroups() async {
    final Database db = await _appDatabase.database;
    final List<Map<String, Object?>> rows = await db.query(
      'medicine_groups',
      where: 'is_active = 1',
      orderBy: 'sort_order ASC, name_ar ASC',
    );
    return rows.map(MedicineGroup.fromMap).toList(growable: false);
  }

  Future<List<MedicineCatalogItem>> listMedicinesByGroup(
    String groupId,
  ) async {
    final Database db = await _appDatabase.database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      '''
      SELECT
        m.*,
        ms.strength_id,
        ms.strength,
        ms.sort_order AS strength_sort_order
      FROM medicines m
      JOIN medicine_group_memberships mgm
        ON mgm.medicine_id = m.medicine_id
      JOIN medicine_strengths ms
        ON ms.medicine_id = m.medicine_id
       AND ms.is_active = 1
      WHERE m.is_active = 1
        AND m.entry_type = 'catalog'
        AND mgm.group_id = ?
      ORDER BY
        m.scientific_name_ar ASC,
        ms.sort_order ASC,
        m.trade_name_ar ASC
      ''',
      <Object?>[groupId],
    );
    final Map<String, List<Map<String, Object?>>> grouped =
        <String, List<Map<String, Object?>>>{};
    for (final Map<String, Object?> row in rows) {
      final String medicineId = row['medicine_id']! as String;
      grouped.putIfAbsent(medicineId, () => <Map<String, Object?>>[]).add(row);
    }
    return grouped.values.map((List<Map<String, Object?>> medicineRows) {
      final Map<String, Object?> first = medicineRows.first;
      return MedicineCatalogItem(
        id: first['medicine_id']! as String,
        scientificNameAr: first['scientific_name_ar']! as String,
        scientificNameEn: first['scientific_name_en']! as String,
        tradeNameAr: first['trade_name_ar']! as String,
        tradeNameEn: first['trade_name_en']! as String,
        descriptionAr: first['description_ar']! as String,
        descriptionEn: first['description_en']! as String,
        imageFile: first['image_file']! as String,
        userImagePath: first['user_image_path'] as String?,
        reviewStatus: first['review_status']! as String,
        strengths:
            medicineRows.map(MedicineStrength.fromMap).toList(growable: false),
      );
    }).toList(growable: false);
  }

  Future<List<Map<String, Object?>>> searchMedicines(
    String query, {
    required String locale,
    String? groupId,
  }) async {
    final Database db = await _appDatabase.database;
    final bool arabic = locale.toLowerCase().startsWith('ar');
    final String normalized =
        arabic ? normalizeArabicSearch(query) : normalizeEnglishSearch(query);
    final String likePattern = _escapeLikePattern(normalized);
    final String searchColumn =
        arabic ? 'm.search_name_ar' : 'm.search_name_en';
    final List<Object?> arguments = <Object?>['%$likePattern%'];
    final String groupFilter;
    if (groupId == null) {
      groupFilter = '';
    } else {
      groupFilter = 'AND mgm.group_id = ?';
      arguments.add(groupId);
    }

    return db.rawQuery(
      '''
      SELECT DISTINCT m.*
      FROM medicines m
      JOIN medicine_group_memberships mgm
        ON mgm.medicine_id = m.medicine_id
      WHERE m.is_active = 1
        AND $searchColumn LIKE ? ESCAPE '\\'
        $groupFilter
      ORDER BY m.trade_name_ar ASC, m.scientific_name_ar ASC
      ''',
      arguments,
    );
  }

  Future<List<MedicineSearchResult>> searchCatalogMedicines(
    String query,
  ) async {
    final String trimmed = query.trim();
    if (trimmed.isEmpty) {
      return const <MedicineSearchResult>[];
    }
    return _queryCatalogMedicines(trimmed);
  }

  Future<List<MedicineSearchResult>> listCatalogMedicines() {
    return _queryCatalogMedicines(null);
  }

  Future<List<MedicineSearchResult>> _queryCatalogMedicines(
    String? query,
  ) async {
    final Database db = await _appDatabase.database;
    final List<Object?> arguments = <Object?>[];
    final String searchFilter;
    if (query == null) {
      searchFilter = '';
    } else {
      searchFilter = '''
        AND (
          m.search_name_ar LIKE ? ESCAPE '\\'
          OR m.search_name_en LIKE ? ESCAPE '\\'
        )
      ''';
      arguments
        ..add('%${_escapeLikePattern(normalizeArabicSearch(query))}%')
        ..add('%${_escapeLikePattern(normalizeEnglishSearch(query))}%');
    }
    final List<Map<String, Object?>> rows = await db.rawQuery(
      '''
      SELECT
        m.*,
        g.group_id,
        g.name_ar AS group_name_ar,
        g.name_en AS group_name_en,
        g.sort_order AS group_sort_order,
        ms.strength_id,
        ms.strength,
        ms.sort_order AS strength_sort_order
      FROM medicines m
      JOIN medicine_group_memberships mgm
        ON mgm.medicine_id = m.medicine_id
      JOIN medicine_groups g
        ON g.group_id = mgm.group_id
       AND g.is_active = 1
      JOIN medicine_strengths ms
        ON ms.medicine_id = m.medicine_id
       AND ms.is_active = 1
      WHERE m.is_active = 1
        AND m.entry_type = 'catalog'
        $searchFilter
      ORDER BY
        m.trade_name_ar ASC,
        m.scientific_name_ar ASC,
        g.sort_order ASC,
        ms.sort_order ASC
      ''',
      arguments,
    );
    final Map<String, List<Map<String, Object?>>> grouped =
        <String, List<Map<String, Object?>>>{};
    for (final Map<String, Object?> row in rows) {
      grouped
          .putIfAbsent(
            row['medicine_id']! as String,
            () => <Map<String, Object?>>[],
          )
          .add(row);
    }
    return grouped.values.map((List<Map<String, Object?>> medicineRows) {
      final Map<String, Object?> first = medicineRows.first;
      final Map<String, MedicineStrength> strengths =
          <String, MedicineStrength>{};
      for (final Map<String, Object?> row in medicineRows) {
        final MedicineStrength strength = MedicineStrength.fromMap(row);
        strengths.putIfAbsent(strength.id, () => strength);
      }
      return MedicineSearchResult(
        medicine: MedicineCatalogItem(
          id: first['medicine_id']! as String,
          scientificNameAr: first['scientific_name_ar']! as String,
          scientificNameEn: first['scientific_name_en']! as String,
          tradeNameAr: first['trade_name_ar']! as String,
          tradeNameEn: first['trade_name_en']! as String,
          descriptionAr: first['description_ar']! as String,
          descriptionEn: first['description_en']! as String,
          imageFile: first['image_file']! as String,
          userImagePath: first['user_image_path'] as String?,
          reviewStatus: first['review_status']! as String,
          strengths: strengths.values.toList(growable: false),
        ),
        group: MedicineGroup(
          id: first['group_id']! as String,
          nameAr: first['group_name_ar']! as String,
          nameEn: first['group_name_en']! as String,
          sortOrder: first['group_sort_order']! as int,
        ),
      );
    }).toList(growable: false);
  }

  Future<Map<String, Object?>?> findMedicine(String medicineId) async {
    final Database db = await _appDatabase.database;
    final List<Map<String, Object?>> rows = await db.query(
      'medicines',
      where: 'medicine_id = ?',
      whereArgs: <Object?>[medicineId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.single;
  }

  Future<void> setUserImagePath(String medicineId, String? imagePath) async {
    final Database db = await _appDatabase.database;
    final int changed = await db.update(
      'medicines',
      <String, Object?>{
        'user_image_path': imagePath,
        'updated_at_utc_ms': DateTime.now().toUtc().millisecondsSinceEpoch,
      },
      where: "medicine_id = ? AND entry_type = 'catalog'",
      whereArgs: <Object?>[medicineId],
    );
    if (changed != 1) {
      throw StateError('The catalog medicine was not found.');
    }
  }

  String _escapeLikePattern(String value) {
    return value
        .replaceAll('\\', '\\\\')
        .replaceAll('%', '\\%')
        .replaceAll('_', '\\_');
  }
}
