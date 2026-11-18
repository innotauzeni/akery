import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../models/product.dart';
import '../../providers/inventory_providers.dart';
import '../../widgets/common.dart';
import 'product_form_screen.dart';

/// Bottom sheet: search all products and pick one. Optionally create a new one.
Future<Product?> pickProduct(BuildContext context, {bool allowCreate = true}) =>
    showModalBottomSheet<Product>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _PickerSheet(allowCreate: allowCreate),
    );

class _PickerSheet extends ConsumerStatefulWidget {
  const _PickerSheet({required this.allowCreate});
  final bool allowCreate;

  @override
  ConsumerState<_PickerSheet> createState() => _PickerSheetState();
}

class _PickerSheetState extends ConsumerState<_PickerSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(allProductsProvider);
    return FractionallySizedBox(
      heightFactor: 0.85,
      child: Padding(
        padding: EdgeInsets.fromLTRB(context.gapMd, 0, context.gapMd, context.gapMd),
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                  hintText: 'Search product…', prefixIcon: Icon(Icons.search)),
              onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
            ),
            SizedBox(height: context.gapSm),
            if (widget.allowCreate)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.add_circle_outline),
                  label: const Text('New product'),
                  onPressed: () async {
                    final created = await Navigator.of(context).push<Product>(
                        MaterialPageRoute(builder: (_) => const ProductFormScreen()));
                    if (created != null && context.mounted) Navigator.pop(context, created);
                  },
                ),
              ),
            Expanded(
              child: products.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('$e')),
                data: (all) {
                  final list = all
                      .where((p) =>
                          _q.isEmpty ||
                          p.name.toLowerCase().contains(_q) ||
                          (p.sizeOrVariant ?? '').toLowerCase().contains(_q) ||
                          (p.barcode ?? '').contains(_q))
                      .toList();
                  if (list.isEmpty) {
                    return const EmptyState(
                        icon: Icons.search_off, title: 'No product found');
                  }
                  return ListView.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final p = list[i];
                      return ListTile(
                        title: Text(p.name),
                        subtitle: Text([
                          if (p.sizeOrVariant != null && p.sizeOrVariant!.isNotEmpty)
                            p.sizeOrVariant!,
                          p.category,
                          'Cost ${Money.format(p.costPrice)}',
                        ].join(' • ')),
                        trailing: StockBadge(p),
                        onTap: () => Navigator.pop(context, p),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
