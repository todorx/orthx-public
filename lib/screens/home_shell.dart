import 'package:flutter/material.dart';

import '../app_features.dart';
import '../services/app_preferences.dart';
import '../services/notification_service.dart';
import '../services/read_aloud.dart';
import '../services/screen_protection.dart';
import '../shell_scope.dart';
import '../theme/app_icons.dart';
import '../theme/app_tab_bar.dart';
import '../theme/app_theme.dart';
import '../theme/readable_width.dart';
import '../viewmodels/bible_viewmodel.dart';
import '../viewmodels/pravoslaven_viewmodel.dart';
import 'bible_screen.dart';
import 'calendar_screen.dart';
import 'discover_screen.dart';
import 'holy_sites_screen.dart';
import 'month_screen.dart';
import 'notification_settings_flow.dart';
import 'prayers_screen.dart';
import 'saints_screen.dart';

/// Capture protection for the Bible text, which is a licensing requirement.
///
/// The Bible screen stays mounted on every tab, so its protection follows the
/// selected tab, not the widget's lifetime: [onTab] acquires it while the
/// Bible tab is shown and releases it otherwise, and [liftWhile] drops it
/// while something that shows no Bible text (the map) is pushed over the tab.
class BibleTabProtection {
  bool _held = false;

  /// Whether protection is held for the Bible tab right now.
  bool get isHeld => _held;

  /// The selected tab changed to [index].
  void onTab(int index) {
    final shown = index == bibleTabIndex;
    if (shown == _held) return;
    _held = shown;
    shown ? ScreenProtection.acquire() : ScreenProtection.release();
  }

  /// Runs [body] with the tab's protection lifted, and puts it back after.
  Future<T> liftWhile<T>(Future<T> Function() body) async {
    final lifted = _held;
    if (lifted) ScreenProtection.release();
    try {
      return await body();
    } finally {
      if (lifted) ScreenProtection.acquire();
    }
  }

  void dispose() {
    if (_held) ScreenProtection.release();
    _held = false;
  }
}

/// The five tabs and what sits behind them.
///
/// Every tab stays alive, so each keeps its state; changing tab fades the
/// incoming one in and lifts it 16 px over 500 ms, and rebuilds only the
/// stack and the tab bar, not the screens.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.isDark,
    required this.onToggleDark,
    this.pravoslavenViewModel,
    this.bibleViewModel,
  });

  final bool isDark;
  final ValueChanged<bool> onToggleDark;

  /// For tests; the shell makes its own otherwise.
  final PravoslavenViewModel? pravoslavenViewModel;
  final BibleViewModel? bibleViewModel;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell>
    with SingleTickerProviderStateMixin {
  late final PravoslavenViewModel _pravoslavenViewModel =
      widget.pravoslavenViewModel ?? PravoslavenViewModel();
  late final BibleViewModel _bibleViewModel =
      widget.bibleViewModel ?? BibleViewModel();

  /// Held outside [State.setState] so that changing tab rebuilds only the
  /// stack and the tab bar. A setState here would rebuild all the screens,
  /// and all but one of them are never visible at the time.
  /// The theme the app shows, for the accessibility sheet to follow.
  late final ValueNotifier<bool> _isDark = ValueNotifier<bool>(widget.isDark);

  @override
  void didUpdateWidget(HomeShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    _isDark.value = widget.isDark;
  }

  final ValueNotifier<int> _currentIndex = ValueNotifier<int>(todayTabIndex);
  final GlobalKey<NavigatorState> _prayersNavigator =
      GlobalKey<NavigatorState>();
  final BibleTabProtection _protection = BibleTabProtection();

  /// 0 to 1 each time the tab changes; drives the incoming screen's entrance.
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: AppMotion.tab,
    value: 1,
  );

  bool _showAdditionalReadings = false;
  DailyNotificationSettings _notifSettings = const DailyNotificationSettings();

  static final List<AppTab> _allTabs = [
    const AppTab(label: 'Денес', icon: AppIcons.today),
    const AppTab(label: 'Календар', icon: AppIcons.calendar),
    const AppTab(label: 'Библија', icon: AppIcons.bible),
    const AppTab(label: 'Молитви', icon: AppIcons.prayers),
    const AppTab(label: 'Откриј', icon: AppIcons.discover),
  ];

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _currentIndex.addListener(_onTabChanged);
  }

  @override
  void dispose() {
    _protection.dispose();
    _currentIndex.dispose();
    _enter.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    _protection.onTab(_currentIndex.value);
    // A reading belongs to the tab it was started on.
    ReadAloud.instance.stop();
    final reduced = AppMotion.reduced(context);
    _enter.duration = AppMotion.tab;
    if (reduced) {
      _enter.value = 1;
    } else {
      _enter.forward(from: 0);
    }
  }

  Future<void> _loadSettings() async {
    final additional = await AppPreferences.showAdditionalReadings();
    final notif = await AppPreferences.loadNotificationSettings();
    if (mounted) {
      setState(() {
        _showAdditionalReadings = additional;
        _notifSettings = notif;
      });
    }
  }

  void _onNavigateToBible(String display) {
    final index = bibleTabIndex;
    if (index == null) return;
    _currentIndex.value = index;
    _bibleViewModel.selectBookByReference(display);
  }

  /// Pushes [route] over the current tab. The routes pushed here (the map,
  /// the saints) show no Bible text, so the Bible tab's capture protection is
  /// lifted while they cover it.
  Future<void> _pushOverTab(Route<void> route) =>
      _protection.liftWhile(() => Navigator.of(context).push(route));

  void _openHolySites() => _pushOverTab(
    MaterialPageRoute<void>(builder: (context) => const HolySitesScreen()),
  );

  /// The saints screen as a page with a back button, optionally already
  /// showing [saintId].
  void _openSaints({String? saintId}) => _pushOverTab(
    MaterialPageRoute<void>(
      builder:
          // The saints screen keeps clear of the status bar itself, so that
          // a saint's icon can run up under it.
          (context) => Scaffold(
            body: ReadableWidth(
              child: SaintsScreen(
                viewModel: _pravoslavenViewModel,
                requestedSaintId: saintId,
              ),
            ),
          ),
    ),
  );

  Future<void> _toggleNotification(bool on) async {
    final settings = await setDailyNotificationEnabled(
      context,
      _notifSettings,
      on,
    );
    if (mounted && settings != null) {
      setState(() => _notifSettings = settings);
    }
  }

  Future<void> _pickNotificationTime() async {
    final settings = await pickDailyNotificationTime(context, _notifSettings);
    if (mounted && settings != null) {
      setState(() => _notifSettings = settings);
    }
  }

  Future<void> _setMonasticFasting(bool v) async {
    final saved = _pravoslavenViewModel.setMonasticFasting(v);
    setState(() {});
    await saved;
    // The scheduled notifications carry the fast in their text.
    await NotificationService.scheduleDaily();
  }

  Future<void> _setShowAdditionalReadings(bool v) async {
    setState(() => _showAdditionalReadings = v);
    await AppPreferences.setShowAdditionalReadings(v);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = manuscriptOf(context);
    // Each entry is built here but kept by key, so a rebuild of the shell
    // updates the screens in place. Today, Bible and Prayers are the earlier
    // screens, which expect the status bar to be cleared for them.
    final all = <Widget>[
      CalendarScreen(
        viewModel: _pravoslavenViewModel,
        showAdditionalReadings: _showAdditionalReadings,
        // Null while the Bible tab is hidden, which makes a reading open the
        // passage in a dialog instead of jumping to a tab that is not there.
        onNavigateToBible: kBibleTabVisible ? _onNavigateToBible : null,
        // Null while the saints are hidden, so a saint opens in a dialog
        // rather than on a screen that is not reachable.
        onNavigateToSaint:
            kSaintsTabVisible ? (id) => _openSaints(saintId: id) : null,
      ),
      MonthScreen(viewModel: _pravoslavenViewModel),
      BibleScreen(viewModel: _bibleViewModel),
      PrayersScreen(
        viewModel: _pravoslavenViewModel,
        navigatorKey: _prayersNavigator,
      ),
      DiscoverScreen(
        onOpenSaints: _openSaints,
        onOpenHolySites: _openHolySites,
        notificationSettings: _notifSettings,
        onToggleNotification: _toggleNotification,
        onPickNotificationTime: _pickNotificationTime,
        monasticFasting: _pravoslavenViewModel.monasticFasting,
        onMonasticFasting: _setMonasticFasting,
        showAdditionalReadings: _showAdditionalReadings,
        onShowAdditionalReadings: _setShowAdditionalReadings,
      ),
    ];
    final screens = visibleTabs(all);
    final tabs = visibleTabs(_allTabs);

    return ShellScope(
      isDark: _isDark,
      onToggleDark: widget.onToggleDark,
      onOpenDiscover: () => _currentIndex.value = discoverTabIndex,
      onOpenToday: () => _currentIndex.value = todayTabIndex,
      // Back pops an open prayer inside the Молитви tab first; from any other
      // tab (a reading opened in the Bible, say) it goes to Today; only from
      // Today does it leave the app.
      child: ValueListenableBuilder<int>(
        valueListenable: _currentIndex,
        builder:
            (context, index, child) => PopScope(
              canPop: index == todayTabIndex,
              onPopInvokedWithResult: (didPop, _) {
                if (didPop) return;
                final prayers = _prayersNavigator.currentState;
                if (index == prayersTabIndex &&
                    prayers != null &&
                    prayers.canPop()) {
                  prayers.pop();
                  return;
                }
                _currentIndex.value = todayTabIndex;
              },
              child: child!,
            ),
        child: Scaffold(
          backgroundColor: tokens.page,
          body: ValueListenableBuilder<int>(
            valueListenable: _currentIndex,
            builder:
                (context, index, _) => IndexedStack(
                  index: index,
                  children: [
                    for (var i = 0; i < screens.length; i++)
                      _TabEntrance(
                        key: ValueKey(visibleTabs(kAllTabLabels)[i]),
                        animation: _enter,
                        active: i == index,
                        child: ReadableWidth(child: screens[i]),
                      ),
                  ],
                ),
          ),
          bottomNavigationBar: ValueListenableBuilder<int>(
            valueListenable: _currentIndex,
            builder:
                (context, index, _) => AppTabBar(
                  tabs: tabs,
                  currentIndex: index,
                  onSelected: (selected) => _currentIndex.value = selected,
                ),
          ),
        ),
      ),
    );
  }
}

/// Fades and lifts the active tab's screen in while [animation] runs. Every
/// tab is wrapped the same way, so a tab's state is never lost to a change of
/// wrapper; only the active one is moved.
class _TabEntrance extends StatelessWidget {
  const _TabEntrance({
    super.key,
    required this.animation,
    required this.active,
    required this.child,
  });

  final Animation<double> animation;
  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(parent: animation, curve: AppMotion.ease);
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: curved,
        child: child,
        builder: (context, child) {
          final v = active ? curved.value : 1.0;
          return Opacity(
            opacity: 0.3 + 0.7 * v,
            child: Transform.translate(
              offset: Offset(0, 16 * (1 - v)),
              child: Transform.scale(scale: 0.985 + 0.015 * v, child: child),
            ),
          );
        },
      ),
    );
  }
}
