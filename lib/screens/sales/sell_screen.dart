import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../models/product.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/sales_providers.dart';
import '../../widgets/common.dart';
import '../../widgets/product_thumb.dart';
import 'checkout_screen.dart';
import 'sales_history_screen.dart';

/// Point of sale: tap products to add them to the cart, then Checkout.
/// Shows selling prices only (no cost) so it is safe for front-office staff.
class SellScreen extends ConsumerStatefulWidget {
  const SellScreen({super.key});

  @override
  ConsumerState<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends ConsumerState<SellScreen> {
  String _search = '';
  String? _category;

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(allProductsProvider);
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const <String>[];
    final cart = ref.watch(cartProvider);
    final total = ref.watch(cartTotalProvider);
    final count = ref.watch(cartCountProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sell'),
        actions: [
          IconButton(
            tooltip: 'Sales history',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const SalesHistoryScreen())),
          ),
        ],
      ),
      bottomNavigationBar: cart.isEmpty
          ? null
          : Container(
              color: Colors.white,
              padding: EdgeInsets.all(context.gapMd),
              child: ContentWidth(
                child: Row(children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('$count item${count == 1 ? '' : 's'}',
                            style: Theme.of(context).textTheme.bodySmall),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(Money.format(total),
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: context.gapMd),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const CheckoutScreen())),
                      icon: const Icon(Icons.shopping_cart_checkout),
                      label: const Text('Checkout'),
                    ),
                  ),
                ]),
              ),
            ),
      body: ContentWidth(
        child: Column(children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
                context.gapMd, context.gapMd, context.gapMd, context.gapSm),
            child: TextField(
              decoration: const InputDecoration(
                  hintText: 'Search product…', prefixIcon: Icon(Icons.search)),
              onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: context.gapMd),
            child: Row(children: [
              ChoiceChip(
                  label: const Text('All'),
                  selected: _category == null,
                  onSelected: (_) => setState(() => _category = null)),
              for (final c in categories) ...[
                SizedBox(width: context.gapSm),
                ChoiceChip(
                    label: Text(c),
                    selected: _category == c,
                    onSelected: (v) => setState(() => _category = v ? c : null)),
              ],
            ]),
          ),
          Expanded(
            child: products.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('$e')),
              data: (all) {
                final list = all
                    .where((p) =>
                        (_category == null || p.category == _category) &&
                        (_search.isEmpty ||
                            p.name.toLowerCase().contains(_search) ||
                            (p.sizeOrVariant ?? '').toLowerCase().contains(_search) ||
                            (p.barcode ?? '').contains(_search)))
                    .toList();
                if (all.isEmpty) {
                  return const EmptyState(
                      icon: Icons.inventory_2_outlined,
                      title: 'No products yet',
                      message: 'Ask the owner to add products in the Stock tab.');
                }
                if (list.isEmpty) {
                  return const EmptyState(icon: Icons.search_off, title: 'No product found');
                }
                return ListView.separated(
                  padding: EdgeInsets.all(context.gapMd),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => SizedBox(height: context.gapSm),
                  itemBuilder: (_, i) => _SellTile(list[i]),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

class _SellTile extends ConsumerWidget {
  const _SellTile(this.p);
  final Product p;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final qty = ref.watch(cartProvider.select(
        (lines) => lines.where((l) => l.product.id == p.id).fold(0, (s, l) => s + l.qty)));
    final cart = ref.read(cartProvider.notifier);
    return Card(
      color: qty > 0 ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.06) : null,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => cart.add(p),
        child: Padding(
          padding: EdgeInsets.all(context.gapMd),
          child: Row(children: [
            ProductThumb(productId: p.id, size: 52, label: p.name),
            SizedBox(width: context.gapSm * 1.5),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                if (p.sizeOrVariant != null && p.sizeOrVariant!.isNotEmpty)
                  Text(p.sizeOrVariant!, style: Theme.of(context).textTheme.bodySmall),
                SizedBox(height: context.gapXs),
                Wrap(spacing: context.gapSm, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text('${Money.format(p.sellingPrice)} ${p.unit}',
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  StockBadge(p),
                ]),
                if (p.hasPack)
                  Padding(
                    padding: EdgeInsets.only(top: context.gapXs),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 34),
                          padding: EdgeInsets.symmetric(horizontal: context.gapSm * 1.5),
                          visualDensity: VisualDensity.compact),
                      // sells a whole pack in one tap: the price is still per item
                      onPressed: () => cart.setQty(p, qty + p.packSize),
                      child: Text('+ ${p.packLabel} of ${p.packSize}'),
                    ),
                  ),
              ]),
            ),
            SizedBox(width: context.gapSm),
            if (qty == 0)
              IconButton.filled(onPressed: () => cart.add(p), icon: const Icon(Icons.add))
            else
              Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton.filledTonal(
                    onPressed: () => cart.setQty(p, qty - 1), icon: const Icon(Icons.remove)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: context.gapSm),
                  child: Text('$qty',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800)),
                ),
                IconButton.filled(onPressed: () => cart.add(p), icon: const Icon(Icons.add)),
              ]),
          ]),
        ),
      ),
    );
  }
}
