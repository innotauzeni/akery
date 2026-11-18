import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../models/product.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/repositories.dart';
import '../../widgets/common.dart';

/// Stock take: count what is physically on the shelf, compare with the system,
/// then apply. Products left blank are not touched.
class StockTakeScreen extends ConsumerStatefulWidget {
  const StockTakeScreen({super.key});

  @override
  ConsumerState<StockTakeScreen> createState() => _StockTakeScreenState();
}

class _StockTakeScreenState extends ConsumerState<StockTakeScreen> {
  List<Product>? _products;
  final _controllers = <int, TextEditingController>{};
  String _search = '';
  String? _category;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    ref.read(productRepoProvider).getAll().then((list) {
      if (!mounted) return;
      setState(() {
        _products = list;
        for (final p in list) {
          _controllers[p.id!] = TextEditingController();
        }
      });
    });
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// productId → counted qty, for rows the user filled in.
  Map<int, int> get _counted => {
        for (final e in _controllers.entries)
          if (int.tryParse(e.value.text) != null) e.key: int.parse(e.value.text)
      };

  Future<void> _review() async {
    final counted = _counted;
    final byId = {for (final p in _products!) p.id!: p};
    final diffs = [
      for (final e in counted.entries)
        if (e.value != byId[e.key]!.quantityInStock) (byId[e.key]!, e.value)
    ];
    var shortUnits = 0, overUnits = 0, shortValue = 0, overValue = 0;
    for (final (p, c) in diffs) {
      final d = c - p.quantityInStock;
      if (d < 0) {
        shortUnits += -d;
        shortValue += -d * p.costPrice;
      } else {
        overUnits += d;
        overValue += d * p.costPrice;
      }
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Review stock take'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${counted.length} products counted • ${diffs.length} differ from the system.'),
                SizedBox(height: ctx.gapSm),
                if (diffs.isEmpty)
                  const Text('Everything matches. 🎉')
                else ...[
                  Text('Shortage: $shortUnits items (${Money.format(shortValue)} at cost)',
                      style: const TextStyle(color: Brand.danger, fontWeight: FontWeight.w600)),
                  Text('Surplus: $overUnits items (${Money.format(overValue)} at cost)',
                      style: const TextStyle(color: Brand.ok, fontWeight: FontWeight.w600)),
                  const Divider(),
                  for (final (p, c) in diffs)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text('${p.name}: ${p.quantityInStock} → $c'),
                    ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Back')),
          FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(120, 44)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Apply counts')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _saving = true);
    final changed = await ref.read(productRepoProvider).applyStockTake(counted,
        note: 'Stock take ${DateFormat('d MMM y').format(DateTime.now())}');
    refreshInventory(ref);
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Stock take saved • $changed products adjusted')));
  }

  @override
  Widget build(BuildContext context) {
    final all = _products;
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const <String>[];
    final shown = all
            ?.where((p) =>
                (_category == null || p.category == _category) &&
                (_search.isEmpty ||
                    p.name.toLowerCase().contains(_search) ||
                    (p.sizeOrVariant ?? '').toLowerCase().contains(_search)))
            .toList() ??
        const <Product>[];
    final counted = _counted.length;

    return Scaffold(
      appBar: AppBar(title: const Text('Stock take')),
      bottomNavigationBar: all == null
          ? null
          : SafeArea(
              child: Container(
                color: Colors.white,
                padding: EdgeInsets.all(context.gapMd),
                child: ContentWidth(
                  child: Row(children: [
                    Expanded(
                      child: Text('Counted $counted of ${all.length}',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700)),
                    ),
                    SizedBox(width: context.gapMd),
                    Expanded(
                      child: FilledButton(
                        onPressed: (_saving || counted == 0) ? null : _review,
                        child: const Text('Review & apply'),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
      body: all == null
          ? const Center(child: CircularProgressIndicator())
          : ContentWidth(
              child: Column(
                children: [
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
                  Padding(
                    padding: EdgeInsets.all(context.gapMd),
                    child: Text(
                      'Count each product on the shelf and type the number. '
                      'Leave blank to skip.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  Expanded(
                    child: shown.isEmpty
                        ? const EmptyState(icon: Icons.inventory_2_outlined, title: 'No products')
                        : ListView.separated(
                            padding: EdgeInsets.fromLTRB(
                                context.gapMd, 0, context.gapMd, context.gapMd),
                            itemCount: shown.length,
                            separatorBuilder: (_, _) => SizedBox(height: context.gapSm),
                            itemBuilder: (_, i) => _CountRow(
                              product: shown[i],
                              controller: _controllers[shown[i].id!]!,
                              onChanged: () => setState(() {}),
                            ),
                          ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _CountRow extends StatelessWidget {
  const _CountRow({required this.product, required this.controller, required this.onChanged});
  final Product product;
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final counted = int.tryParse(controller.text);
    final diff = counted == null ? null : counted - product.quantityInStock;
    final (text, color) = switch (diff) {
      null => ('System: ${product.quantityInStock}', null as Color?),
      0 => ('Matches ✓', Brand.ok),
      < 0 => ('Short by ${-diff}', Brand.danger),
      _ => ('Over by $diff', Brand.warn),
    };
    return Card(
      child: Padding(
        padding: EdgeInsets.all(context.gapMd),
        child: Row(children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.name,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                if (product.sizeOrVariant != null && product.sizeOrVariant!.isNotEmpty)
                  Text(product.sizeOrVariant!, style: Theme.of(context).textTheme.bodySmall),
                Text(text,
                    style: TextStyle(color: color, fontWeight: FontWeight.w600)),
                if (diff != null && diff != 0)
                  Text('System: ${product.quantityInStock}',
                      style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          SizedBox(width: context.gapMd),
          Expanded(
            flex: 2,
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
              decoration: const InputDecoration(labelText: 'Counted'),
              onChanged: (_) => onChanged(),
            ),
          ),
        ]),
      ),
    );
  }
}
