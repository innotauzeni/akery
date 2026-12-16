import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/customer_providers.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/sales_providers.dart';
import '../auth/login_screen.dart';
import '../customers/customers_screen.dart';
import '../fiscal/fiscal_screen.dart';
import '../expenses/expenses_screen.dart';
import '../more/backup_screen.dart';
import '../more/staff_screen.dart';
import '../products/products_screen.dart';
import '../reports/reports_screen.dart';
import '../sales/sales_history_screen.dart';
import '../sales/sell_screen.dart';
import '../settings/settings_screen.dart';
import '../settings/sync_status_screen.dart';
import '../ai/ai_chat_screen.dart';
import '../stock/pricing_calculator_screen.dart';
import '../stock/restock_screen.dart';
import '../suppliers/suppliers_screen.dart';
import '../stock/stock_entry_screen.dart';
import '../stock/stock_take_screen.dart';

/// Side menu with every back-office area, grouped.
class DashboardDrawer extends ConsumerWidget {
  const DashboardDrawer({super.key});

  void _go(BuildContext context, Widget page) {
    Navigator.of(context).pop(); // close the drawer
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);

    Widget group(String label) => Padding(
          padding: EdgeInsets.fromLTRB(context.gapMd * 1.25, context.gapMd, context.gapMd, context.gapXs),
          child: Text(label.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        );

    Widget item(IconData icon, String label, VoidCallback onTap, {bool selected = false, Color? color}) =>
        Padding(
          padding: EdgeInsets.symmetric(horizontal: context.gapSm),
          child: ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            selected: selected,
            selectedTileColor: Brand.purple.withValues(alpha: 0.10),
            selectedColor: Brand.purple,
            iconColor: color,
            textColor: color,
            leading: Icon(icon),
            title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            onTap: onTap,
          ),
        );

    return Drawer(
      backgroundColor: Colors.white,
      child: Column(children: [
        // ---- header ----
        Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(
              context.gapMd * 1.25,
              MediaQuery.paddingOf(context).top + context.gapMd,
              context.gapMd,
              context.gapMd * 1.25),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
                colors: [Brand.purple, Brand.deepPurple],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: MediaQuery.sizeOf(context).width * 0.38,
                child: Image.asset('assets/logo_small.jpg', fit: BoxFit.contain),
              ),
            ),
            SizedBox(height: context.gapMd),
            Row(children: [
              CircleAvatar(
                backgroundColor: Brand.gold,
                child: Text((user?.name.isNotEmpty ?? false) ? user!.name[0].toUpperCase() : '?',
                    style: const TextStyle(color: Brand.deepPurple, fontWeight: FontWeight.w800)),
              ),
              SizedBox(width: context.gapSm * 1.5),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(user?.name ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                  Text(user?.email ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                ]),
              ),
            ]),
          ]),
        ),
        // ---- menu ----
        Expanded(
          child: ListView(padding: EdgeInsets.zero, children: [
            group('Main'),
            item(Icons.dashboard_rounded, 'Dashboard', () => Navigator.of(context).pop(),
                selected: true),
            item(Icons.point_of_sale_rounded, 'New sale', () => _go(context, const SellScreen())),
            item(Icons.receipt_long_outlined, 'Sales history',
                () => _go(context, const SalesHistoryScreen())),
            group('Inventory'),
            item(Icons.inventory_2_outlined, 'Products', () {
              ref.read(lowStockOnlyProvider.notifier).state = false;
              _go(context, const ProductsScreen());
            }),
            item(Icons.playlist_add_rounded, 'Stock entry', () => _go(context, const StockEntryScreen())),
            item(Icons.fact_check_outlined, 'Stock take', () => _go(context, const StockTakeScreen())),
            item(Icons.local_shipping_outlined, 'Suppliers & what I owe', () => _go(context, const SuppliersScreen())),
            item(Icons.calculate_outlined, 'Profit & price calculator',
                () => _go(context, const PricingCalculatorScreen())),
            item(Icons.insights_outlined, 'Smart restock', () => _go(context, const RestockScreen())),
            if (ref.read(currentUserProvider)?.isOwner ?? false)
              item(Icons.auto_awesome_outlined, 'Ask AI', () => _go(context, const AiChatScreen())),
            group('People'),
            item(Icons.people_outline_rounded, 'Customers & credit', () {
              ref.read(customerFilterProvider.notifier).state = CustomerFilter.all;
              _go(context, const CustomersScreen());
            }),
            item(Icons.groups_outlined, 'Staff & access', () => _go(context, const StaffScreen())),
            group('Finance'),
            item(Icons.payments_outlined, 'Expenses', () => _go(context, const ExpensesScreen())),
            item(Icons.bar_chart_rounded, 'Reports', () => _go(context, const ReportsScreen())),
            group('System'),
            item(Icons.sync_rounded, 'Sync status', () => _go(context, const SyncStatusScreen())),
            item(Icons.verified_outlined, 'Fiscal (ZIMRA)', () => _go(context, const FiscalScreen())),
            item(Icons.backup_outlined, 'Backup & data', () => _go(context, const BackupScreen())),
            item(Icons.settings_outlined, 'Settings', () => _go(context, const SettingsScreen())),
            SizedBox(height: context.gapSm),
          ]),
        ),
        // ---- footer ----
        const Divider(height: 1),
        SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: context.gapSm),
            child: item(Icons.logout_rounded, 'Log out', () {
              ref.read(currentUserProvider.notifier).state = null;
              ref.read(cartProvider.notifier).clear();
              Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
            }, color: Brand.danger),
          ),
        ),
      ]),
    );
  }
}
