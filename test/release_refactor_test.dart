import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('treatment forms use the shared schedule components', () {
    const List<String> formFiles = <String>[
      'lib/presentation/catalog/add_catalog_treatment_screen.dart',
      'lib/presentation/medication/add_medication_screen.dart',
      'lib/presentation/treatments/edit_treatment_screen.dart',
    ];
    for (final String path in formFiles) {
      final String source = File(path).readAsStringSync();
      expect(source, contains('TreatmentDateRangeEditor('), reason: path);
      expect(source, contains('ReminderTimesEditor('), reason: path);
    }
    for (final String path in formFiles.skip(1)) {
      expect(
        File(path).readAsStringSync(),
        contains('MedicineImageEditor('),
        reason: path,
      );
    }
  });

  test('dosage form is not exposed in medication details', () {
    final String source = File(
      'lib/presentation/catalog/medicine_details_screen.dart',
    ).readAsStringSync();
    expect(source, isNot(contains('dosageForm')));
  });

  test('Arabic notification text is neutral', () {
    final String source = File(
      'lib/notifications/medication_notification_scheduler.dart',
    ).readAsStringSync();
    expect(source, isNot(contains('افتحي')));
    expect(source, isNot(contains('طلبتِ')));
  });

  test('main navigation keeps four tab navigators alive', () {
    final String source = File(
      'lib/presentation/navigation/main_navigation_shell.dart',
    ).readAsStringSync();
    expect(source, contains('IndexedStack('));
    expect(source, contains('NavigationBar('));
    expect(source, contains('GlobalKey<NavigatorState>'));
    expect(source, contains("strings.text('bloodPressureTab')"));
  });

  test('medicine autocomplete is available only in the add flow', () {
    final String home = File(
      'lib/presentation/home/home_screen.dart',
    ).readAsStringSync();
    final String addFlow = File(
      'lib/presentation/treatments/select_medication_group_screen.dart',
    ).readAsStringSync();
    final String search = File(
      'lib/presentation/catalog/medicine_search_screen.dart',
    ).readAsStringSync();

    expect(home, isNot(contains('MedicineAutocompleteField(')));
    expect(home, isNot(contains('homeMedicineSearchBar')));
    expect(addFlow, contains('MedicineAutocompleteField('));
    expect(search, contains('Autocomplete<MedicineSearchResult>('));
    expect(search, contains('listCatalogMedicines()'));
    expect(search, contains('prefixSearchRank('));
    expect(search, isNot(contains('.contains(arabicQuery)')));
    expect(search, isNot(contains('.contains(englishQuery)')));
  });

  test('home renders the actual doses scheduled for today', () {
    final String source = File(
      'lib/presentation/home/home_screen.dart',
    ).readAsStringSync();
    expect(source, contains('_TodayDosesPreview('));
    expect(source, contains('dose.tradeNameAr'));
    expect(source, contains('dose.tradeNameEn'));
    expect(source, isNot(contains('_QuickActionCard(')));
  });

  test('future weekly days use a neutral scheduled color', () {
    final String source = File(
      'lib/presentation/home/home_screen.dart',
    ).readAsStringSync();
    expect(
      source,
      contains(
        'WeeklyAdherenceStatus.scheduled => '
        'Theme.of(context).colorScheme.outline',
      ),
    );
  });
  test('notification deep links are routed by the navigation shell', () {
    final String shell = File(
      'lib/presentation/navigation/main_navigation_shell.dart',
    ).readAsStringSync();
    final String home = File(
      'lib/presentation/home/home_screen.dart',
    ).readAsStringSync();

    expect(shell, contains('onDoseSelected'));
    expect(shell, contains('_openDoseFromNotification'));
    expect(shell, contains('setState(() => _selectedIndex = 0)'));
    expect(shell, contains('DoseDetailsScreen('));
    expect(home, isNot(contains('onDoseSelected')));
  });

  test('long-lived tab screens listen for data refreshes', () {
    final String shell = File(
      'lib/presentation/navigation/main_navigation_shell.dart',
    ).readAsStringSync();
    final String home = File(
      'lib/presentation/home/home_screen.dart',
    ).readAsStringSync();
    final String today = File(
      'lib/presentation/today/today_doses_screen.dart',
    ).readAsStringSync();
    final String treatments = File(
      'lib/presentation/treatments/my_treatments_screen.dart',
    ).readAsStringSync();

    expect(shell, contains('ValueNotifier<int>'));
    expect(home, contains('refreshListenable.addListener'));
    expect(today, contains('refreshListenable.addListener'));
    expect(treatments, contains('refreshListenable.addListener'));
  });

}
