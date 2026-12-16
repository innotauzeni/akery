import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../models/product.dart';
import '../../providers/inventory_providers.dart';
import '../../widgets/common.dart';
import '../../widgets/product_thumb.dart';
import 'product_detail_screen.dart';
import 'product_form_screen.dart';

class ProductsScreen extends ConsumerWidget {
  const ProductsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(productListProvider);
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const <String>[];
    final selected = ref.watch(productCategoryFilterProvider);
    final lowOnly = ref.watch(lowStockOnlyProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Products')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const ProductFormScreen())),
        icon: const Icon(Icons.add),
        label: const Text('Add product'),
      ),
      body: ContentWidth(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(context.gapMd, context.gapMd, context.gapMd, context.gapSm),
              child: TextField(
                decoration: const InputDecoration(
                    hintText: 'Search products…', prefixIcon: Icon(Icons.search)),
                onChanged: (v) => ref.read(productSearchProvider.notifier).state = v,
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: context.gapMd),
              child: Row(children: [
                FilterChip(
                  label: const Text('All'),
                  selected: selected == null && !lowOnly,
                  onSelected: (_) {
                    ref.read(productCategoryFilterProvider.notifier).state = null;
                    ref.read(lowStockOnlyProvider.notifier).state = false;
                  },
                ),
                SizedBox(width: context.gapSm),
                FilterChip(
                  avatar: const Icon(Icons.warning_amber_rounded, size: 18),
                  label: const Text('Low stock'),
                  selected: lowOnly,
                  onSelected: (v) => ref.read(lowStockOnlyProvider.notifier).state = v,
                ),
                for (final c in categories) ...[
                  SizedBox(width: context.gapSm),
                  FilterChip(
                    label: Text(c),
                    selected: selected == c,
                    onSelected: (v) =>
                        ref.read(productCategoryFilterProvider.notifier).state = v ? c : null,
                  ),
                ],
              ]),
            ),
            Expanded(
              child: products.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('$e')),
                data: (list) => list.isEmpty
                    ? EmptyState(
                        icon: Icons.inventory_2_outlined,
                        title: 'No products yet',
                        message: 'Tap "Add product" to create your first one.',
                      )
                    : ListView.separated(
                        padding: EdgeInsets.fromLTRB(
                            context.gapMd, context.gapMd, context.gapMd, context.gapXl * 3),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => SizedBox(height: context.gapSm),
                        itemBuilder: (_, i) => _ProductCard(list[i]),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => ProductDetailScreen(productId: p.id!))),
          child: Padding(
            padding: EdgeInsets.all(context.gapMd),
            child: Row(
              children: [
                ProductThumb(productId: p.id, size: 56, label: p.name),
                SizedBox(width: context.gapMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      Text(
                        [
                          p.category,
                          if (p.sizeOrVariant != null && p.sizeOrVariant!.isNotEmpty)
                            p.sizeOrVariant!,
                        ].join(' • '),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      SizedBox(height: context.gapXs),
                      Text(
                          'Sells ${Money.format(p.sellingPrice)} ${p.unit}'
                          '${p.hasPack ? ' • ${p.packDescription}' : ''}',
                          style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ),
                ),
                SizedBox(width: context.gapSm),
                StockBadge(p),
              ],
            ),
          ),
        ),
      );
}
