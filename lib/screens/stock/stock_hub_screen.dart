import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../providers/inventory_providers.dart';
import '../../widgets/common.dart';
import '../products/products_screen.dart';
import 'pricing_calculator_screen.dart';
import '../suppliers/suppliers_screen.dart';
import 'restock_screen.dart';
import 'stock_entry_screen.dart';
import 'stock_take_screen.dart';

/// Back-office inventory home: totals + shortcuts.
class StockHubScreen extends ConsumerWidget {
  const StockHubScreen({super.key});

  void _open(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(inventorySummaryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Stock & inventory')),
      body: ContentWidth(
        child: ListView(
          padding: context.pagePadding,
          children: [
            summary.when(
              loading: () => const Padding(
                  padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => Text('$e'),
              data: (s) => AdaptiveGrid(minTileWidth: 150, children: [
                StatTile(
                    label: 'Products', value: '${s.products}', icon: Icons.category_outlined),
                StatTile(
                    label: 'Items in stock', value: '${s.units}', icon: Icons.inventory_2_outlined),
                StatTile(
                    label: 'Stock value (cost)',
                    value: Money.format(s.costValue),
                    icon: Icons.account_balance_wallet_outlined),
                StatTile(
                    label: 'Stock value (selling)',
                    value: Money.format(s.retailValue),
                    icon: Icons.sell_outlined,
                    color: Brand.ok),
                StatTile(
                    label: 'Low stock',
                    value: '${s.lowStock}',
                    icon: Icons.warning_amber_rounded,
                    color: Brand.warn,
                    onTap: () {
                      ref.read(lowStockOnlyProvider.notifier).state = true;
                      _open(context, const ProductsScreen());
                    }),
                StatTile(
                    label: 'Out of stock',
                    value: '${s.outOfStock}',
                    icon: Icons.remove_shopping_cart_outlined,
                    color: Brand.danger),
              ]),
            ),
            SizedBox(height: context.gapLg),
            Text('What do you want to do?',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            SizedBox(height: context.gapSm),
            ActionCard(
              icon: Icons.playlist_add,
              title: 'Stock entry',
              subtitle: 'Receive new stock – many products at once',
              onTap: () => _open(context, const StockEntryScreen()),
            ),
            SizedBox(height: context.gapSm),
            ActionCard(
              icon: Icons.fact_check_outlined,
              title: 'Stock take',
              subtitle: 'Count the shelf and fix differences',
              onTap: () => _open(context, const StockTakeScreen()),
            ),
            SizedBox(height: context.gapSm),
            ActionCard(
              icon: Icons.local_shipping_outlined,
              title: 'Suppliers & what I owe',
              subtitle: 'Who you buy from, purchases on credit and payments',
              onTap: () => _open(context, const SuppliersScreen()),
            ),
            SizedBox(height: context.gapSm),
            ActionCard(
              icon: Icons.insights_outlined,
              title: 'Smart restock',
              subtitle: 'What to buy and how many, from your own sales',
              onTap: () => _open(context, const RestockScreen()),
            ),
            SizedBox(height: context.gapSm),
            ActionCard(
              icon: Icons.calculate_outlined,
              title: 'Profit & price calculator',
              subtitle: 'Bought 24 for 18.50? See your profit and what to charge',
              onTap: () => _open(context, const PricingCalculatorScreen()),
            ),
            SizedBox(height: context.gapSm),
            ActionCard(
              icon: Icons.inventory_2_outlined,
              title: 'Products',
              subtitle: 'Add, edit, search and filter',
              onTap: () {
                ref.read(lowStockOnlyProvider.notifier).state = false;
                _open(context, const ProductsScreen());
              },
            ),
          ],
        ),
      ),
    );
  }
}
