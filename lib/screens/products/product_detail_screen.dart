import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants.dart';
import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../models/product.dart';
import '../../models/stock_movement.dart';
import '../../providers/inventory_providers.dart';
import '../../widgets/common.dart';
import '../../widgets/product_thumb.dart';
import 'product_form_screen.dart';
import 'stock_dialogs.dart';

class ProductDetailScreen extends ConsumerWidget {
  const ProductDetailScreen({super.key, required this.productId});
  final int productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(productProvider(productId));
    final moves = ref.watch(movementsProvider(productId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Product'),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () {
              final p = async.valueOrNull;
              if (p != null) {
                Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => ProductFormScreen(product: p)));
              }
            },
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (p) {
          if (p == null) return const EmptyState(icon: Icons.search_off, title: 'Product not found');
          return ContentWidth(
            child: ListView(
              padding: context.pagePadding,
              children: [
                _Header(p),
                SizedBox(height: context.gapMd),
                Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => showRestockDialog(context, ref, p),
                      icon: const Icon(Icons.add_box_outlined),
                      label: const Text('Restock'),
                    ),
                  ),
                  SizedBox(width: context.gapMd),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => showAdjustDialog(context, ref, p),
                      icon: const Icon(Icons.remove_circle_outline),
                      label: const Text('Remove'),
                    ),
                  ),
                ]),
                SizedBox(height: context.gapLg),
                Text('Stock history',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
                SizedBox(height: context.gapSm),
                moves.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Text('$e'),
                  data: (list) => list.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(16), child: Text('No stock movements yet.'))
                      : Card(
                          child: Column(children: [
                            for (var i = 0; i < list.length; i++) ...[
                              if (i > 0) const Divider(height: 1),
                              _MoveTile(list[i]),
                            ]
                          ]),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) {
    final margin = p.sellingPrice - p.costPrice;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(context.gapMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ProductThumb(productId: p.id, size: 72, label: p.name),
              SizedBox(width: context.gapMd),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.name,
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  Text([
                    p.category,
                    if (p.sizeOrVariant != null && p.sizeOrVariant!.isNotEmpty) p.sizeOrVariant!,
                  ].join(' • ')),
                  SizedBox(height: context.gapXs),
                  StockBadge(p),
                ]),
              ),
            ]),
            SizedBox(height: context.gapMd),
            AdaptiveGrid(minTileWidth: 120, children: [
              _kv(context, 'In stock', p.hasPack ? p.stockAsPacks() : '${p.quantityInStock} ${p.unitLabel(p.quantityInStock)}'),
              if (p.hasPack) _kv(context, 'Items in total', '${p.quantityInStock}'),
              _kv(context, 'Cost (each)', Money.format(p.costPrice)),
              if (p.hasPack && p.packCost != null)
                _kv(context, 'Cost per ${p.packLabel}', Money.format(p.packCost!)),
              _kv(context, 'Selling (each)', Money.format(p.sellingPrice)),
              _kv(context, 'Profit each', Money.format(margin),
                  color: margin >= 0 ? Brand.ok : Brand.danger),
              if (p.hasPack) _kv(context, 'Pack', p.packDescription),
              _kv(context, 'Stock value (cost)', Money.format(p.quantityInStock * p.costPrice)),
              _kv(context, 'Warn at', '${p.lowStockLevel}'),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _kv(BuildContext context, String k, String v, {Color? color}) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(k, style: Theme.of(context).textTheme.bodySmall),
          Text(v,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700, color: color)),
        ],
      );
}

class _MoveTile extends StatelessWidget {
  const _MoveTile(this.m);
  final StockMovement m;

  @override
  Widget build(BuildContext context) {
    final plus = m.quantity > 0;
    final label = switch (m.type) {
      MovementType.restock => 'Stock added',
      MovementType.sale => 'Sold',
      MovementType.adjustment => 'Adjustment',
      MovementType.returned => 'Returned',
    };
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: (plus ? Brand.ok : Brand.danger).withValues(alpha: 0.12),
        child: Icon(plus ? Icons.arrow_upward : Icons.arrow_downward,
            color: plus ? Brand.ok : Brand.danger),
      ),
      title: Text('$label  ${plus ? '+' : ''}${m.quantity}'),
      subtitle: Text([
        DateFormat('d MMM y, HH:mm').format(m.date),
        if (m.note != null && m.note!.isNotEmpty) m.note!,
      ].join(' • ')),
    );
  }
}
