import 'package:flutter/material.dart';

import '../../data/repositories/blood_pressure_repository.dart';
import '../../data/repositories/catalog_repository.dart';
import '../../data/repositories/dose_event_repository.dart';
import '../../data/repositories/profile_repository.dart';
import '../../data/repositories/treatment_repository.dart';
import '../../domain/models/patient_profile.dart';
import '../../l10n/app_strings.dart';
import '../../notifications/medication_notification_scheduler.dart';
import '../home/home_screen.dart';
import '../pressure/blood_pressure_screen.dart';
import '../today/dose_details_screen.dart';
import '../today/today_doses_screen.dart';
import '../treatments/my_treatments_screen.dart';
import '../widgets/adheraly_page_route.dart';

class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({
    required this.profile,
    required this.profileRepository,
    required this.onProfileChanged,
    super.key,
  });

  final PatientProfile profile;
  final ProfileRepository profileRepository;
  final Future<void> Function() onProfileChanged;

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell>
    with WidgetsBindingObserver {
  final List<GlobalKey<NavigatorState>> _navigatorKeys =
      List<GlobalKey<NavigatorState>>.generate(
    4,
    (_) => GlobalKey<NavigatorState>(),
  );
  final ValueNotifier<int> _doseRefreshSignal = ValueNotifier<int>(0);

  int _selectedIndex = 0;
  int? _openingDoseEventId;
  int? _queuedDoseEventId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    MedicationNotificationScheduler.instance.onDoseSelected =
        _onNotificationSelected;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      final int? doseEventId =
          MedicationNotificationScheduler.instance.takePendingDoseEventId();
      if (doseEventId != null) {
        _openDoseFromNotification(doseEventId);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAfterResume();
    }
  }

  Future<void> _refreshAfterResume() async {
    try {
      await MedicationNotificationScheduler.instance.synchronizeIfPermitted();
    } on Object {
      // Data still refreshes below; notification synchronization can retry on
      // the next resume without blocking the visible application.
    } finally {
      _pulseDoseRefresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    MedicationNotificationScheduler.instance.onDoseSelected = null;
    _doseRefreshSignal.dispose();
    super.dispose();
  }

  void _pulseDoseRefresh() {
    if (!mounted) {
      return;
    }
    _doseRefreshSignal.value += 1;
  }

  void _selectTab(int index) {
    if (index == _selectedIndex) {
      _navigatorKeys[index].currentState?.popUntil((Route<dynamic> route) {
        return route.isFirst;
      });
      _pulseDoseRefresh();
      return;
    }
    setState(() => _selectedIndex = index);
    _pulseDoseRefresh();
  }

  void _onNotificationSelected(int doseEventId) {
    MedicationNotificationScheduler.instance.takePendingDoseEventId();
    _openDoseFromNotification(doseEventId);
  }

  Future<void> _openDoseFromNotification(int doseEventId) async {
    if (!mounted) {
      return;
    }
    if (_openingDoseEventId != null) {
      _queuedDoseEventId = doseEventId;
      return;
    }

    _openingDoseEventId = doseEventId;
    try {
      if (_selectedIndex != 0) {
        setState(() => _selectedIndex = 0);
        await Future<void>.delayed(Duration.zero);
      }

      final NavigatorState? navigator = _navigatorKeys[0].currentState;
      if (navigator == null) {
        WidgetsBinding.instance.addPostFrameCallback((Duration _) {
          if (mounted) {
            _openDoseFromNotification(doseEventId);
          }
        });
        return;
      }
      navigator.popUntil((Route<dynamic> route) => route.isFirst);
      await navigator.push<bool>(
        AdheralyPageRoute<bool>(
          builder: (BuildContext context) => DoseDetailsScreen(
            doseEventId: doseEventId,
            repository: DoseEventRepository(),
          ),
        ),
      );
      _pulseDoseRefresh();
    } finally {
      _openingDoseEventId = null;
      final int? queued = _queuedDoseEventId;
      _queuedDoseEventId = null;
      if (queued != null && mounted && queued != doseEventId) {
        _openDoseFromNotification(queued);
      }
    }
  }

  Widget _tabNavigator(int index) {
    return Navigator(
      key: _navigatorKeys[index],
      onGenerateRoute: (RouteSettings settings) {
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (BuildContext context) {
            return switch (index) {
              0 => HomeScreen(
                  repository: CatalogRepository(),
                  profile: widget.profile,
                  profileRepository: widget.profileRepository,
                  onProfileChanged: widget.onProfileChanged,
                  refreshListenable: _doseRefreshSignal,
                ),
              1 => TodayDosesScreen(
                  repository: DoseEventRepository(),
                  refreshListenable: _doseRefreshSignal,
                ),
              2 => MyTreatmentsScreen(
                  repository: TreatmentRepository(),
                  refreshListenable: _doseRefreshSignal,
                ),
              _ => BloodPressureScreen(
                  repository: BloodPressureRepository(),
                ),
            };
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: List<Widget>.generate(4, _tabNavigator),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectTab,
        destinations: <NavigationDestination>[
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: strings.text('home'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.today_outlined),
            selectedIcon: const Icon(Icons.today_rounded),
            label: strings.text('today'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.medication_outlined),
            selectedIcon: const Icon(Icons.medication_rounded),
            label: strings.text('treatmentsTab'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.monitor_heart_outlined),
            selectedIcon: const Icon(Icons.monitor_heart_rounded),
            label: strings.text('bloodPressureTab'),
          ),
        ],
      ),
    );
  }
}
