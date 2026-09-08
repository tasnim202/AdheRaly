import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';
import 'search_normalizer.dart';

class CatalogImporter {
  CatalogImporter({AppDatabase? appDatabase})
      : _appDatabase = appDatabase ?? AppDatabase.instance;

  final AppDatabase _appDatabase;

  Future<void> importAsset(
    String assetPath, {
    bool allowDrafts = false,
    bool requireReleaseCatalog = false,
  }) async {
    final String source = await rootBundle.loadString(assetPath);
    final Map<String, Object?> root = Map<String, Object?>.from(
      jsonDecode(source) as Map,
    );
    final _CatalogBundle bundle = _CatalogBundle.parse(root);
    bundle.validate(
      allowDrafts: allowDrafts,
      requireReleaseCatalog: requireReleaseCatalog,
    );

    final Database db = await _appDatabase.database;
    final int now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await db.transaction((Transaction txn) async {
      await txn.update('medicine_groups', <String, Object?>{'is_active': 0});
      await txn.update(
        'medicines',
        <String, Object?>{'is_active': 0},
        where: "entry_type = 'catalog'",
      );
      await txn.rawUpdate(
        '''
        UPDATE medicine_strengths
        SET is_active = 0
        WHERE medicine_id IN (
          SELECT medicine_id FROM medicines WHERE entry_type = 'catalog'
        )
        ''',
      );

      for (final Map<String, Object?> group in bundle.groups) {
        final Map<String, Object?> values = <String, Object?>{
          'group_id': group['group_id'],
          'name_ar': group['name_ar'],
          'name_en': group['name_en'],
          'sort_order': group['sort_order'],
          'is_active': 1,
          'updated_at_utc_ms': now,
        };
        final int changed = await txn.update(
          'medicine_groups',
          values,
          where: 'group_id = ?',
          whereArgs: <Object?>[group['group_id']],
        );
        if (changed == 0) {
          await txn.insert('medicine_groups', values);
        }
      }

      for (final Map<String, Object?> medicine in bundle.medicines) {
        final List<Object?> strengths = medicine['strengths']! as List<Object?>;
        final String searchableStrengths = strengths.join(' ');
        final String searchableArabic = normalizeArabicSearch(
          '${medicine['scientific_name_ar']} ${medicine['trade_name_ar']} '
          '$searchableStrengths',
        );
        final String searchableEnglish = normalizeEnglishSearch(
          '${medicine['scientific_name_en']} ${medicine['trade_name_en']} '
          '$searchableStrengths',
        );

        final String medicineId = medicine['medicine_id']! as String;
        final Map<String, Object?> values = <String, Object?>{
          'medicine_id': medicineId,
          'entry_type': 'catalog',
          'scientific_name_ar': medicine['scientific_name_ar'],
          'scientific_name_en': medicine['scientific_name_en'],
          'trade_name_ar': medicine['trade_name_ar'],
          'trade_name_en': medicine['trade_name_en'],
          'dosage_form_ar': medicine['dosage_form_ar'],
          'dosage_form_en': medicine['dosage_form_en'],
          'description_ar': medicine['description_ar'],
          'description_en': medicine['description_en'],
          'image_file': medicine['image_file'],
          'source_name': medicine['source_name'],
          'source_url': medicine['source_url'],
          'review_status': medicine['review_status'],
          'reviewed_by': medicine['reviewed_by'],
          'reviewed_at': medicine['reviewed_at'],
          'image_permission_ref': medicine['image_permission_ref'],
          'search_name_ar': searchableArabic,
          'search_name_en': searchableEnglish,
          'is_active': 1,
          'updated_at_utc_ms': now,
        };
        final int changed = await txn.update(
          'medicines',
          values,
          where: 'medicine_id = ?',
          whereArgs: <Object?>[medicineId],
        );
        if (changed == 0) {
          await txn.insert('medicines', <String, Object?>{
            ...values,
            'strength': null,
          });
        }

        for (int index = 0; index < strengths.length; index++) {
          final String strength = strengths[index]! as String;
          final String strengthId = _strengthId(medicineId, strength);
          final Map<String, Object?> strengthValues = <String, Object?>{
            'strength_id': strengthId,
            'medicine_id': medicineId,
            'strength': strength,
            'sort_order': index + 1,
            'is_active': 1,
            'updated_at_utc_ms': now,
          };
          final int strengthChanged = await txn.update(
            'medicine_strengths',
            strengthValues,
            where: 'strength_id = ?',
            whereArgs: <Object?>[strengthId],
          );
          if (strengthChanged == 0) {
            await txn.insert('medicine_strengths', strengthValues);
          }
        }

        await _backfillLegacyTreatmentStrength(txn, medicineId);

        await txn.delete(
          'medicine_group_memberships',
          where: 'medicine_id = ?',
          whereArgs: <Object?>[medicineId],
        );
        final List<Object?> groupIds = medicine['group_ids']! as List<Object?>;
        final String primaryGroupId = medicine['primary_group_id']! as String;
        for (final Object? groupId in groupIds) {
          await txn.insert('medicine_group_memberships', <String, Object?>{
            'medicine_id': medicineId,
            'group_id': groupId,
            'is_primary': groupId == primaryGroupId ? 1 : 0,
          });
        }
      }

      await _setMetadata(txn, 'schema_version', '${bundle.schemaVersion}');
      await _setMetadata(txn, 'catalog_version', bundle.catalogVersion);
      await _setMetadata(txn, 'imported_at_utc_ms', '$now');
    });
  }

  Future<void> _backfillLegacyTreatmentStrength(
    Transaction txn,
    String medicineId,
  ) async {
    await txn.rawUpdate(
      '''
      UPDATE treatment_plans
      SET medicine_strength_id = (
        SELECT ms.strength_id
        FROM medicine_strengths ms
        JOIN medicines m ON m.medicine_id = ms.medicine_id
        WHERE ms.medicine_id = treatment_plans.medicine_id
          AND ms.is_active = 1
          AND lower(trim(ms.strength)) = lower(trim(m.strength))
        ORDER BY ms.sort_order ASC, ms.strength_id ASC
        LIMIT 1
      )
      WHERE medicine_id = ?
        AND medicine_strength_id IS NULL
        AND EXISTS (
          SELECT 1
          FROM medicine_strengths ms
          JOIN medicines m ON m.medicine_id = ms.medicine_id
          WHERE ms.medicine_id = treatment_plans.medicine_id
            AND ms.is_active = 1
            AND lower(trim(ms.strength)) = lower(trim(m.strength))
        )
      ''',
      <Object?>[medicineId],
    );
    await txn.rawUpdate(
      '''
      UPDATE treatment_plans
      SET medicine_strength_id = (
        SELECT ms.strength_id
        FROM medicine_strengths ms
        WHERE ms.medicine_id = treatment_plans.medicine_id
          AND ms.is_active = 1
        ORDER BY ms.sort_order ASC, ms.strength_id ASC
        LIMIT 1
      )
      WHERE medicine_id = ?
        AND medicine_strength_id IS NULL
        AND (
          SELECT COUNT(*)
          FROM medicine_strengths ms
          WHERE ms.medicine_id = treatment_plans.medicine_id
            AND ms.is_active = 1
        ) = 1
      ''',
      <Object?>[medicineId],
    );
  }

  String _strengthId(String medicineId, String strength) {
    final String suffix = strength
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return '${medicineId}_$suffix';
  }

  Future<void> _setMetadata(
    Transaction txn,
    String key,
    String value,
  ) async {
    final int changed = await txn.update(
      'catalog_metadata',
      <String, Object?>{'metadata_value': value},
      where: 'metadata_key = ?',
      whereArgs: <Object?>[key],
    );
    if (changed == 0) {
      await txn.insert('catalog_metadata', <String, Object?>{
        'metadata_key': key,
        'metadata_value': value,
      });
    }
  }
}

class _CatalogBundle {
  static const int releaseGroupCount = 7;

  _CatalogBundle({
    required this.schemaVersion,
    required this.catalogVersion,
    required this.groups,
    required this.medicines,
  });

  final int schemaVersion;
  final String catalogVersion;
  final List<Map<String, Object?>> groups;
  final List<Map<String, Object?>> medicines;

  factory _CatalogBundle.parse(Map<String, Object?> root) {
    List<Map<String, Object?>> mapsAt(String key) {
      final List<Object?> values = (root[key] as List<Object?>?) ?? <Object?>[];
      return values
          .map((Object? item) => Map<String, Object?>.from(item! as Map))
          .toList(growable: false);
    }

    return _CatalogBundle(
      schemaVersion: root['schema_version']! as int,
      catalogVersion: root['catalog_version']! as String,
      groups: mapsAt('groups'),
      medicines: mapsAt('medicines'),
    );
  }

  void validate({
    required bool allowDrafts,
    required bool requireReleaseCatalog,
  }) {
    if (schemaVersion != 2) {
      throw const FormatException('Unsupported catalog schema version.');
    }
    if (catalogVersion.trim().isEmpty) {
      throw const FormatException('catalog_version is required.');
    }
    if (groups.isEmpty || groups.length > 7) {
      throw const FormatException(
        'A development catalog must define between 1 and 7 groups.',
      );
    }
    if (requireReleaseCatalog && groups.length != releaseGroupCount) {
      throw const FormatException(
        'A release catalog must define exactly 7 groups.',
      );
    }
    if (requireReleaseCatalog && medicines.isEmpty) {
      throw const FormatException(
        'A release catalog must contain at least one medicine.',
      );
    }

    const List<String> groupRequired = <String>[
      'group_id',
      'name_ar',
      'name_en',
      'sort_order',
    ];
    const List<String> medicineRequired = <String>[
      'medicine_id',
      'scientific_name_ar',
      'scientific_name_en',
      'trade_name_ar',
      'trade_name_en',
      'strengths',
      'dosage_form_ar',
      'dosage_form_en',
      'description_ar',
      'description_en',
      'image_file',
      'source_name',
      'source_url',
      'review_status',
      'image_permission_ref',
      'group_ids',
      'primary_group_id',
    ];

    final Set<String> groupIds = <String>{};
    for (final Map<String, Object?> group in groups) {
      _requireFields(group, groupRequired, 'group');
      final String id = group['group_id']! as String;
      if (!groupIds.add(id)) {
        throw FormatException('Duplicate group_id: $id');
      }
    }

    final Set<String> medicineIds = <String>{};
    for (final Map<String, Object?> medicine in medicines) {
      _requireFields(medicine, medicineRequired, 'medicine');
      final String id = medicine['medicine_id']! as String;
      if (!medicineIds.add(id)) {
        throw FormatException('Duplicate medicine_id: $id');
      }
      final String reviewStatus = medicine['review_status']! as String;
      if ((!allowDrafts || requireReleaseCatalog) &&
          reviewStatus != 'approved') {
        throw FormatException('Medicine $id has not been approved.');
      }
      if (reviewStatus == 'approved') {
        _requireFields(
          medicine,
          const <String>['reviewed_by', 'reviewed_at'],
          'approved medicine',
        );
      }

      final List<Object?> strengths = medicine['strengths']! as List<Object?>;
      if (strengths.isEmpty ||
          strengths.any(
            (Object? value) => value is! String || value.trim().isEmpty,
          )) {
        throw FormatException('Medicine $id needs at least one strength.');
      }
      if (strengths.toSet().length != strengths.length) {
        throw FormatException('Medicine $id contains a duplicate strength.');
      }

      final List<Object?> links = medicine['group_ids']! as List<Object?>;
      final String primary = medicine['primary_group_id']! as String;
      if (links.isEmpty || !links.contains(primary)) {
        throw FormatException('Medicine $id needs a linked primary group.');
      }
      if (links.toSet().length != links.length) {
        throw FormatException('Medicine $id contains a duplicate group link.');
      }
      for (final Object? groupId in links) {
        if (!groupIds.contains(groupId)) {
          throw FormatException(
              'Medicine $id references unknown group $groupId.');
        }
      }
    }
  }

  static void _requireFields(
    Map<String, Object?> item,
    List<String> fields,
    String type,
  ) {
    for (final String field in fields) {
      final Object? value = item[field];
      if (value == null || (value is String && value.trim().isEmpty)) {
        throw FormatException('$type is missing $field.');
      }
    }
  }
}
