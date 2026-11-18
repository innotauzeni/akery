import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/currency.dart';
import '../../core/date_range.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/customer_providers.dart';
import '../../providers/dashboard_providers.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/settings_providers.dart';
import '../../providers/sync_providers.dart';
import '../../widgets/common.dart';
import '../../widgets/dashboard_charts.dart';
import '../../widgets/reminder_sheet.dart';
import '../customers/customer_detail_screen.dart';
import '../customers/customer_form_screen.dart';
import '../customers/customers_screen.dart';
import '../expenses/expenses_screen.dart';
import '../more/backup_screen.dart';
import '../products/product_detail_screen.dart';
import '../products/product_form_screen.dart';
import '../products/products_screen.dart';
import '../reports/reports_screen.dart';
import '../sales/sell_screen.dart';
import '../settings/sync_status_screen.dart';
import '../stock/stock_entry_screen.dart';
import 'dashboard_drawer.dart';

const _wide = 1100.0;
const _upLight = Color(0xFF7CFFB2); // trend colours on the purple header
const _downLight = Color(0xFFFFB4AB);

void _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

/// Owner dashboard: header with the headline number, quick actions, KPIs,
/// 7-day chart, best sellers, stock health, overdue customers and low stock.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shop = ref.watch(appSettingsProvider).valueOrNull?.shopName ?? 'Akery';
    final overdueCount = ref.watch(creditSummaryProvider).valueOrNull?.overdueCustomers ?? 0;
    final syncing = ref.watch(syncControllerProvider);

    return Scaffold(
      drawer: const DashboardDrawer(),
      appBar: AppBar(
        backgroundColor: Brand.purple,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(shop,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          Text(DateFormat('EEEE, d MMMM').format(DateTime.now()),
              style: const TextStyle(fontSize: 12.5, color: Colors.white70)),
        ]),
        actions: [
          IconButton(
            tooltip: 'Overdue customers',
            onPressed: () {
              ref.read(customerFilterProvider.notifier).state = CustomerFilter.overdue;
              _push(context, const CustomersScreen());
            },
            icon: Badge(
              isLabelVisible: overdueCount > 0,
              label: Text('$overdueCount'),
              child: const Icon(Icons.notifications_none_rounded),
            ),
          ),
          IconButton(
            tooltip: 'Sync now',
            onPressed: syncing
                ? null
                : () async {
                    final r = await ref.read(syncControllerProvider.notifier).run(force: true);
                    if (r != null && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r.message)));
                    }
                  },
            icon: syncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.sync_rounded),
          ),
          SizedBox(width: context.gapXs),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => refreshInventory(ref),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const _Header(),
            ContentWidth(
              maxWidth: _wide,
              child: Padding(
                padding: context.pagePadding,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const _QuickActions(),
                  SizedBox(height: context.gapMd),
                  const _BackupReminder(),
                  const _Kpis(),
                  SizedBox(height: context.gapMd),
                  AdaptiveGrid(minTileWidth: 340, children: const [
                    _WeekChartCard(),
                    _TopProductsCard(),
                    _StockHealthCard(),
                    _OverdueCard(),
                    _LowStockCard(),
                  ]),
                  SizedBox(height: context.gapLg),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── header ─────────────────────────

class _Header extends ConsumerWidget {
  const _Header();

  String _greeting() {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = (ref.watch(currentUserProvider)?.name ?? '').split(' ').first;
    final period = ref.watch(dashboardPeriodProvider);
    final stats = ref.watch(periodStatsProvider(period)).valueOrNull;
    final prev = ref.watch(previousStatsProvider(period)).valueOrNull;
    final online = ref.watch(onlineProvider).valueOrNull ?? false;
    final last = ref.watch(lastSyncedProvider).valueOrNull;
    final pending = ref.watch(pendingSyncProvider).valueOrNull ?? 0;
    final pct = (stats == null || prev == null) ? null : percentChange(stats.sales, prev.sales);
    final onDark = Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white70);

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Brand.purple, Brand.deepPurple]),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(context.gapMd, context.gapSm, context.gapMd, context.gapMd * 1.25),
      child: ContentWidth(
        maxWidth: _wide,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${_greeting()}${name.isEmpty ? '' : ', $name'}',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: Colors.white, fontWeight: FontWeight.w600)),
          SizedBox(height: context.gapMd),
          // period pills
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              for (final p in Period.values)
                Expanded(
                  child: GestureDetector(
                    onTap: () => ref.read(dashboardPeriodProvider.notifier).state = p,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: EdgeInsets.symmetric(vertical: context.gapSm * 1.1),
                      decoration: BoxDecoration(
                        color: p == period ? Colors.white : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(periodLabel(p),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: p == period ? Brand.purple : Colors.white)),
                    ),
                  ),
                ),
            ]),
          ),
          SizedBox(height: context.gapMd * 1.25),
          Text('Total sales', style: onDark),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              stats == null ? '—' : Money.format(stats.sales),
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: -0.5),
            ),
          ),
          SizedBox(height: context.gapSm),
          if (pct != null)
            _DeltaChip(pct: pct, label: previousLabel(period), onDark: true)
          else
            Text(stats != null && stats.sales > 0 ? 'No ${previousLabel(period)} to compare' : 'No sales yet',
                style: onDark),
          SizedBox(height: context.gapMd),
          // status strip
          InkWell(
            onTap: () => _push(context, const SyncStatusScreen()),
            borderRadius: BorderRadius.circular(8),
            child: Row(children: [
              Icon(Icons.circle, size: 10, color: online ? _upLight : Colors.orangeAccent),
              SizedBox(width: context.gapXs * 1.5),
              Text(online ? 'Online' : 'Offline', style: onDark?.copyWith(color: Colors.white)),
              SizedBox(width: context.gapMd),
              Expanded(
                child: Text(
                  last == null
                      ? 'Not synced yet'
                      : 'Synced ${DateFormat('d MMM, HH:mm').format(last)}',
                  overflow: TextOverflow.ellipsis,
                  style: onDark,
                ),
              ),
              if (pending > 0)
                Text('$pending waiting ›',
                    style: onDark?.copyWith(decoration: TextDecoration.underline)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _DeltaChip extends StatelessWidget {
  const _DeltaChip({required this.pct, required this.label, this.onDark = false});
  final double pct;
  final String label;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final up = pct >= 0;
    final color = up ? (onDark ? _upLight : Brand.ok) : (onDark ? _downLight : Brand.danger);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: context.gapSm,
      children: [
        Container(
          padding: EdgeInsets.symmetric(horizontal: context.gapSm, vertical: context.gapXs),
          decoration: BoxDecoration(
              color: color.withValues(alpha: onDark ? 0.18 : 0.12),
              borderRadius: BorderRadius.circular(99)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, size: 14, color: color),
            const SizedBox(width: 2),
            Text('${pct.abs().toStringAsFixed(pct.abs() < 10 ? 1 : 0)}%',
                style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 13)),
          ]),
        ),
        Text('vs $label',
            style: TextStyle(
                fontSize: 12.5, color: onDark ? Colors.white70 : Theme.of(context).hintColor)),
      ],
    );
  }
}

// ───────────────────────── quick actions ─────────────────────────

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, Widget)>[
      (Icons.point_of_sale_rounded, 'New sale', const SellScreen()),
      (Icons.playlist_add_rounded, 'Stock in', const StockEntryScreen()),
      (Icons.add_box_outlined, 'Product', const ProductFormScreen()),
      (Icons.person_add_alt_1_rounded, 'Customer', const CustomerFormScreen()),
      (Icons.payments_outlined, 'Expense', const ExpensesScreen()),
      (Icons.bar_chart_rounded, 'Reports', const ReportsScreen()),
    ];
    final w = 74 * context.scale;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final (icon, label, page) in items)
          SizedBox(
            width: w,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _push(context, page),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: context.gapXs),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    padding: EdgeInsets.all(context.gapSm * 1.5),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.6)),
                    ),
                    child: Icon(icon, color: Brand.purple),
                  ),
                  SizedBox(height: context.gapXs * 1.5),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .labelMedium
                          ?.copyWith(fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

// ───────────────────────── KPI tiles ─────────────────────────

class _Kpis extends ConsumerWidget {
  const _Kpis();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(dashboardPeriodProvider);
    final s = ref.watch(periodStatsProvider(period)).valueOrNull;
    final p = ref.watch(previousStatsProvider(period)).valueOrNull;
    final owed = ref.watch(creditSummaryProvider).valueOrNull;
    if (s == null) {
      return const Padding(
          padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
    }
    double? d(int cur, int? prev) => prev == null ? null : percentChange(cur, prev);
    return AdaptiveGrid(minTileWidth: 155, children: [
      _Kpi(
        label: s.expenses > 0 ? 'Profit (after expenses)' : 'Profit',
        value: Money.format(s.netProfit),
        icon: Icons.trending_up_rounded,
        color: s.netProfit >= 0 ? Brand.ok : Brand.danger,
        pct: d(s.netProfit, p?.netProfit),
        prevLabel: previousLabel(period),
      ),
      _Kpi(
        label: 'Cash received',
        value: Money.format(s.cashReceived),
        icon: Icons.account_balance_wallet_outlined,
        color: Brand.purple,
        pct: d(s.cashReceived, p?.cashReceived),
        prevLabel: previousLabel(period),
      ),
      _Kpi(
        label: 'Credit given',
        value: Money.format(s.credit),
        icon: Icons.hourglass_bottom_rounded,
        color: Brand.warn,
      ),
      _Kpi(
        label: 'Owed to you (all)',
        value: Money.format(owed?.totalOwing ?? 0),
        icon: Icons.groups_2_outlined,
        color: Brand.danger,
        onTap: () => _push(context, const CustomersScreen()),
      ),
    ]);
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.pct,
    this.prevLabel,
    this.onTap,
  });
  final String label, value;
  final IconData icon;
  final Color color;
  final double? pct;
  final String? prevLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(context.gapMd),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: EdgeInsets.all(context.gapSm),
                decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: color, size: 22 * context.scale),
              ),
              SizedBox(height: context.gapSm * 1.5),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3)),
              ),
              SizedBox(height: context.gapXs),
              Text(label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall),
              if (pct != null) ...[
                SizedBox(height: context.gapSm),
                _DeltaChip(pct: pct!, label: prevLabel ?? ''),
              ],
            ]),
          ),
        ),
      );
}

// ───────────────────────── cards ─────────────────────────

class _DashCard extends StatelessWidget {
  const _DashCard({required this.title, this.subtitle, this.action, this.onAction, required this.child});
  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: EdgeInsets.all(context.gapMd),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  if (subtitle != null)
                    Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
                ]),
              ),
              if (action != null)
                TextButton(
                    style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact, padding: EdgeInsets.zero),
                    onPressed: onAction,
                    child: Text(action!)),
            ]),
            SizedBox(height: context.gapSm),
            child,
          ]),
        ),
      );
}

class _WeekChartCard extends ConsumerWidget {
  const _WeekChartCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bars = ref.watch(last7DaysProvider).valueOrNull;
    final total = bars?.fold<int>(0, (s, b) => s + b.total) ?? 0;
    return _DashCard(
      title: 'Sales, last 7 days',
      subtitle: bars == null ? null : '${Money.format(total)} in total • tap a bar',
      child: bars == null
          ? const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
          : (total == 0
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: Text('No sales in the last 7 days')))
              : SalesBarChart(bars: bars)),
    );
  }
}

class _TopProductsCard extends ConsumerWidget {
  const _TopProductsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(dashboardPeriodProvider);
    final list = ref.watch(topProductsProvider(period)).valueOrNull;
    final maxQty = (list == null || list.isEmpty) ? 1 : list.first.quantity;
    return _DashCard(
      title: 'Best sellers',
      subtitle: periodLabel(period),
      child: list == null
          ? const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
          : list.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16), child: Text('Nothing sold in this period yet.'))
              : Column(children: [
                  for (var i = 0; i < list.length; i++)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: context.gapXs * 1.5),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Text('${i + 1}',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: Theme.of(context).hintColor)),
                          SizedBox(width: context.gapSm),
                          Expanded(
                            child: Text(list[i].name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                          ),
                          Text('${list[i].quantity} sold • ${Money.format(list[i].revenue)}',
                              style: Theme.of(context).textTheme.bodySmall),
                        ]),
                        SizedBox(height: context.gapXs),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: list[i].quantity / maxQty,
                            minHeight: 6 * context.scale,
                            backgroundColor: Brand.purple.withValues(alpha: 0.08),
                            valueColor: AlwaysStoppedAnimation(i == 0 ? Brand.gold : Brand.purple),
                          ),
                        ),
                      ]),
                    ),
                ]),
    );
  }
}

class _StockHealthCard extends ConsumerWidget {
  const _StockHealthCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(inventorySummaryProvider).valueOrNull;
    return _DashCard(
      title: 'Stock health',
      subtitle: s == null ? null : '${s.products} products • ${s.units} items',
      action: 'Manage',
      onAction: () {
        ref.read(lowStockOnlyProvider.notifier).state = false;
        _push(context, const ProductsScreen());
      },
      child: s == null
          ? const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              StockHealthBar(
                  healthy: s.products - s.lowStock - s.outOfStock, low: s.lowStock, out: s.outOfStock),
              SizedBox(height: context.gapMd),
              Row(children: [
                Expanded(child: _kv(context, 'Stock value (cost)', Money.format(s.costValue))),
                Expanded(child: _kv(context, 'If all sold', Money.format(s.retailValue))),
              ]),
            ]),
    );
  }

  Widget _kv(BuildContext context, String k, String v) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(k, style: Theme.of(context).textTheme.bodySmall),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(v,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800)),
          ),
        ],
      );
}

class _OverdueCard extends ConsumerWidget {
  const _OverdueCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list =
        ref.watch(allBalancesProvider).valueOrNull?.where((b) => b.overdue > 0).toList() ?? const [];
    return _DashCard(
      title: 'Overdue customers',
      subtitle: list.isEmpty ? null : 'Tap to send a reminder',
      action: 'See all',
      onAction: () {
        ref.read(customerFilterProvider.notifier).state = CustomerFilter.overdue;
        _push(context, const CustomersScreen());
      },
      child: list.isEmpty
          ? const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Nobody is overdue 🎉'))
          : Column(children: [
              for (final b in list.take(5))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: CircleAvatar(
                    radius: 18,
                    backgroundColor: Brand.danger.withValues(alpha: 0.12),
                    child: Text(b.customer.name.isEmpty ? '?' : b.customer.name[0].toUpperCase(),
                        style: const TextStyle(color: Brand.danger, fontWeight: FontWeight.w800)),
                  ),
                  title: Text(b.customer.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(b.customer.phone ?? 'No phone'),
                  trailing: Text(Money.format(b.overdue),
                      style: const TextStyle(color: Brand.danger, fontWeight: FontWeight.w800)),
                  onTap: () => showReminderSheet(context, b.customer),
                  onLongPress: () =>
                      _push(context, CustomerDetailScreen(customerId: b.customer.id!)),
                ),
            ]),
    );
  }
}

class _LowStockCard extends ConsumerWidget {
  const _LowStockCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(allProductsProvider).valueOrNull ?? const [];
    final low = all.where((p) => p.isLowStock).toList()
      ..sort((a, b) => a.quantityInStock.compareTo(b.quantityInStock));
    return _DashCard(
      title: 'Low stock',
      action: 'See all',
      onAction: () {
        ref.read(lowStockOnlyProvider.notifier).state = true;
        _push(context, const ProductsScreen());
      },
      child: low.isEmpty
          ? const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Stock levels look good 👍'))
          : Column(children: [
              for (final p in low.take(5))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(p.category),
                  trailing: StockBadge(p),
                  onTap: () => _push(context, ProductDetailScreen(productId: p.id!)),
                ),
            ]),
    );
  }
}

/// Nudges the owner to back up when there is no backup in the last 7 days.
class _BackupReminder extends ConsumerWidget {
  const _BackupReminder();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(lastBackupProvider);
    if (!async.hasValue) return const SizedBox.shrink();
    final last = async.value;
    final stale = last == null || DateTime.now().difference(last).inDays >= 7;
    if (!stale) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(bottom: context.gapMd),
      child: Card(
        color: Brand.warn.withValues(alpha: 0.10),
        child: ListTile(
          leading: const Icon(Icons.backup_outlined, color: Brand.warn),
          title: const Text('Back up your data', style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(last == null
              ? 'You have not made a backup yet.'
              : 'Last backup: ${DateFormat('d MMM').format(last)}.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _push(context, const BackupScreen()),
        ),
      ),
    );
  }
}
