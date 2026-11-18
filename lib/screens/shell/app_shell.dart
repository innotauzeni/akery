import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/customer_providers.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/repositories.dart';
import '../../providers/settings_providers.dart';
import '../../providers/sync_providers.dart';
import '../../services/background_service.dart';
import '../../services/notification_service.dart';
import '../auth/pin_lock_screen.dart';
import '../customers/customers_screen.dart';
import '../home/dashboard_screen.dart';
import '../more/more_screen.dart';
import '../sales/sell_screen.dart';
import '../stock/stock_hub_screen.dart';

class _Dest {
  const _Dest(this.label, this.icon, this.page);
  final String label;
  final IconData icon;
  final Widget page;
}

/// Role-based navigation.
///  Owner (back office): Home, Sell, Stock, More
///  Staff (front office): Sell, Account
/// Bottom bar on phones, side rail on tablets / landscape.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> with WidgetsBindingObserver {
  /// Ask for the PIN again after the app has been in the background this long.
  static const _lockAfter = Duration(seconds: 60);

  int _index = 0;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  DateTime? _pausedAt;
  bool _locked = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final since = _pausedAt;
      _pausedAt = null;
      if (since != null && DateTime.now().difference(since) >= _lockAfter) _lockIfPin();
    }
  }

  Future<void> _lockIfPin() async {
    if (_locked) return;
    final pin = ref.read(pinServiceProvider);
    final me = ref.read(currentUserProvider);
    if (me == null || !await pin.isSet() || await pin.userId() != me.id) return;
    if (!mounted || _locked) return;
    _locked = true;
    await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const PinLockScreen(resumeMode: true)));
    _locked = false;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Sync when the phone comes online (and once at start-up).
    _connSub = Connectivity().onConnectivityChanged.listen((r) {
      if (r.any((e) => e != ConnectivityResult.none)) {
        ref.read(syncControllerProvider.notifier).run();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(syncControllerProvider.notifier).run();
    });
    // Mark sales overdue when their due date has passed.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final owner = ref.read(currentUserProvider)?.isOwner ?? false;
      if (owner) _setUpOwnerReminders();
      final n = await ref.read(saleRepoProvider).refreshOverdue();
      if (n > 0 && mounted) refreshInventory(ref);
    });
  }

  Future<void> _setUpOwnerReminders() async {
    NotificationService.tapped.addListener(_openOverdue);
    if (NotificationService.launchedFromNotification) {
      NotificationService.launchedFromNotification = false;
      _openOverdue();
    }
    await NotificationService.requestPermission();
    try {
      await BackgroundService.applySettings(await ref.read(appSettingsProvider.future));
    } catch (_) {}
  }

  void _openOverdue() {
    if (!mounted) return;
    ref.read(customerFilterProvider.notifier).state = CustomerFilter.overdue;
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const CustomersScreen()));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connSub?.cancel();
    NotificationService.tapped.removeListener(_openOverdue);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final owner = user?.isOwner ?? false;
    final dests = <_Dest>[
      if (owner) const _Dest('Home', Icons.dashboard_outlined, DashboardScreen()),
      const _Dest('Sell', Icons.point_of_sale, SellScreen()),
      if (owner) const _Dest('Stock', Icons.inventory_2_outlined, StockHubScreen()),
      if (owner) const _Dest('Customers', Icons.people_outline, CustomersScreen()),
      const _Dest('More', Icons.menu, MoreScreen()),
    ];
    final index = _index.clamp(0, dests.length - 1);
    final body = IndexedStack(index: index, children: [for (final d in dests) d.page]);

    if (context.isWide) {
      return Scaffold(
        body: Row(children: [
          NavigationRail(
            selectedIndex: index,
            labelType: NavigationRailLabelType.all,
            backgroundColor: Colors.white,
            leading: Padding(
              padding: EdgeInsets.symmetric(vertical: context.gapMd),
              child: CircleAvatar(
                  backgroundColor: Brand.purple,
                  child: Text(
                      (user?.name.isNotEmpty ?? false) ? user!.name[0].toUpperCase() : '?',
                      style: const TextStyle(color: Brand.gold, fontWeight: FontWeight.bold))),
            ),
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: [
              for (final d in dests)
                NavigationRailDestination(icon: Icon(d.icon), label: Text(d.label)),
            ],
          ),
          Expanded(child: body),
        ]),
      );
    }
    return Scaffold(
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final d in dests) NavigationDestination(icon: Icon(d.icon), label: d.label),
        ],
      ),
    );
  }
}

