import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/currency.dart';
import '../../core/restock_advisor.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../providers/repositories.dart';
import '../../widgets/common.dart';
import 'stock_entry_screen.dart';

final restockProvider =
    FutureProvider.autoDispose.family<List<RestockSuggestion>, int>((ref, days) async {
  final now = DateTime.now();
  final from = now.subtract(Duration(days: days));
  final to = now.add(const Duration(days: 1));
  final sales = await ref.read(saleRepoProvider).productSales(from, to);
  final products = await ref.read(productRepoProvider).getAll();
  return RestockAdvisor(lookBackDays: days).advise(products, {for (final s in sales) s.productId: s.quantity});
});

/// "What should I buy?" from your own sales. No internet and no AI needed.
class RestockScreen extends ConsumerStatefulWidget {
  const RestockScreen({super.key});

  @override
  ConsumerState<RestockScreen> createState() => _RestockScreenState();
}

class _RestockScreenState extends ConsumerState<RestockScreen> {
  int _days = 30;
  final _skipped = <int>{};

  Color _color(Urgency u) => switch (u) {
        Urgency.now => Brand.danger,
        Urgency.soon => Brand.gold,
        Urgency.ok => Brand.ok,
        Urgency.slow => Colors.blueGrey,
      };

  String _label(Urgency u) => switch (u) {
        Urgency.now => 'Buy now',
        Urgency.soon => 'Buy soon',
        Urgency.ok => 'Fine',
        Urgency.slow => 'Slow seller',
      };

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(restockProvider(_days));
    return Scaffold(
      appBar: AppBar(title: const Text('Smart restock')),
      body: ContentWidth(
        child: data.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Could not work this out: $e')),
          data: (all) {
            final buy = all.where((s) => s.buyQty > 0).toList();
            final chosen = buy.where((s) => !_skipped.contains(s.product.id)).toList();
            final cost = chosen.fold<int>(0, (a, s) => a + s.costCents);
            return Column(children: [
              Padding(
                padding: EdgeInsets.fromLTRB(context.gapMd, context.gapSm, context.gapMd, 0),
                child: Wrap(spacing: context.gapSm, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  const Text('Based on sales of the last'),
                  for (final d in const [7, 30, 90])
                    ChoiceChip(
                      label: Text('$d days'),
                      selected: _days == d,
                      onSelected: (_) => setState(() {
                        _days = d;
                        _skipped.clear();
                      }),
                    ),
                ]),
              ),
              Expanded(
                child: all.isEmpty
                    ? const EmptyState(
                        icon: Icons.insights_outlined,
                        title: 'Nothing to suggest yet',
                        message: 'Make some sales and this list will tell you what to buy and how much.')
                    : ListView.builder(
                        padding: context.pagePadding,
                        itemCount: all.length,
                        itemBuilder: (_, i) {
                          final s = all[i];
                          final p = s.product;
                          final c = _color(s.urgency);
                          final canBuy = s.buyQty > 0;
                          return Card(
                            child: Padding(
                              padding: EdgeInsets.all(context.gapSm),
                              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                if (canBuy)
                                  Checkbox(
                                    value: !_skipped.contains(p.id),
                                    onChanged: (v) => setState(() {
                                      if (v == true) {
                                        _skipped.remove(p.id);
                                      } else {
                                        _skipped.add(p.id!);
                                      }
                                    }),
                                  )
                                else
                                  const SizedBox(width: 48),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Row(children: [
                                      Expanded(
                                        child: Text(
                                            p.displayName,
                                            style: const TextStyle(fontWeight: FontWeight.w800)),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                            color: c.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(99)),
                                        child: Text(_label(s.urgency),
                                            style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 12)),
                                      ),
                                    ]),
                                    const SizedBox(height: 2),
                                    Text('In stock ${p.quantityInStock}  •  sold ${s.soldQty} in $_days days',
                                        style: Theme.of(context).textTheme.bodySmall),
                                    Text(s.reason, style: Theme.of(context).textTheme.bodySmall),
                                    if (canBuy)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(
                                          'Buy ${s.buyQty} ${p.unitLabel(s.buyQty)}'
                                          '${p.hasPack ? ' (${p.stockAsPacks(s.buyQty)})' : ''}'
                                          '  •  about ${Money.format(s.costCents)}',
                                          style: const TextStyle(fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                  ]),
                                ),
                              ]),
                            ),
                          );
                        },
                      ),
              ),
              if (chosen.isNotEmpty)
                SafeArea(
                  top: false,
                  child: ContentWidth(
                    child: Padding(
                      padding: EdgeInsets.all(context.gapMd),
                      child: FilledButton.icon(
                        icon: const Icon(Icons.playlist_add),
                        label: Text('Start stock entry: ${chosen.length} item${chosen.length == 1 ? '' : 's'}, about ${Money.format(cost)}'),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => StockEntryScreen(
                                suggested: [for (final s in chosen) (product: s.product, items: s.buyQty)]),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ]);
          },
        ),
      ),
    );
  }
}
