import 'package:flutter/material.dart';

import '../../core/currency.dart';
import '../../core/pricing.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/inputs.dart';

/// "I bought 24 roll-ons for 18.50: what is my profit, and what should I sell them for?"
///
/// Opened from Stock → Pricing calculator, or from the product form ("Help me price this"),
/// in which case [returnPrice] is true and a chosen price is handed back (in cents).
class PricingCalculatorScreen extends StatefulWidget {
  const PricingCalculatorScreen({
    super.key,
    this.initialQty,
    this.initialTotalCostCents,
    this.productName,
    this.returnPrice = false,
  });

  final int? initialQty;
  final int? initialTotalCostCents;
  final String? productName;
  final bool returnPrice;

  @override
  State<PricingCalculatorScreen> createState() => _PricingCalculatorScreenState();
}

class _PricingCalculatorScreenState extends State<PricingCalculatorScreen> {
  bool _inPacks = false;
  late final _qty = TextEditingController(text: widget.initialQty == null ? '' : '${widget.initialQty}');
  late final _total = TextEditingController(
      text: widget.initialTotalCostCents == null ? '' : centsToText(widget.initialTotalCostCents!));
  final _packs = TextEditingController();
  final _perPack = TextEditingController();
  final _packCost = TextEditingController();
  final _custom = TextEditingController();
  int _selected = 1; // index of the chosen suggestion; -1 = the custom price
  double _discount = 5;

  @override
  void dispose() {
    for (final c in [_qty, _total, _packs, _perPack, _packCost, _custom]) {
      c.dispose();
    }
    super.dispose();
  }

  void _refresh() => setState(() {});

  PricingCalc? _calc() {
    int qty;
    int total;
    if (_inPacks) {
      final packs = int.tryParse(_packs.text) ?? 0;
      final per = int.tryParse(_perPack.text) ?? 0;
      final cost = Money.parse(_packCost.text) ?? 0;
      qty = packs * per;
      total = packs * cost;
    } else {
      qty = int.tryParse(_qty.text) ?? 0;
      total = Money.parse(_total.text) ?? 0;
    }
    final c = PricingCalc(qty: qty, totalCostCents: total);
    return c.isValid ? c : null;
  }

  static const _labels = ['Competitive', 'Fair', 'Good', 'Premium'];

  @override
  Widget build(BuildContext context) {
    final calc = _calc();
    final gap = SizedBox(height: context.gapMd);
    final sym = Money.symbol;

    PriceResult? chosen;
    List<PriceResult> options = const [];
    PriceResult? mine;
    if (calc != null) {
      options = calc.standardOptions();
      final customCents = Money.parse(_custom.text);
      if (customCents != null && customCents > 0) mine = calc.evaluate(customCents);
      chosen = (_selected == -1 && mine != null) ? mine : options[_selected.clamp(0, 3)];
    }

    return Scaffold(
      appBar: AppBar(title: Text(widget.productName == null ? 'Profit & price calculator' : 'Price: ${widget.productName}')),
      body: ContentWidth(
        child: ListView(
          padding: context.pagePadding,
          children: [
            // ───────── what did you buy ─────────
            Card(
              child: Padding(
                padding: EdgeInsets.all(context.gapMd),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('What did you buy?',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  SizedBox(height: context.gapSm),
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: false, label: Text('Single items')),
                      ButtonSegment(value: true, label: Text('In packs / cases')),
                    ],
                    selected: {_inPacks},
                    onSelectionChanged: (s) => setState(() => _inPacks = s.first),
                  ),
                  gap,
                  if (!_inPacks) ...[
                    IntField(controller: _qty, label: 'How many did you get?', helper: 'e.g. 24', onChanged: (_) => _refresh()),
                    gap,
                    MoneyField(controller: _total, label: 'Total you paid for all of them', onChanged: (_) => _refresh()),
                  ] else ...[
                    IntField(controller: _packs, label: 'How many packs / cases?', helper: 'e.g. 9', onChanged: (_) => _refresh()),
                    gap,
                    IntField(controller: _perPack, label: 'Items in one pack', helper: 'e.g. 12', onChanged: (_) => _refresh()),
                    gap,
                    MoneyField(controller: _packCost, label: 'What one pack costs', onChanged: (_) => _refresh()),
                  ],
                ]),
              ),
            ),
            gap,

            if (calc == null)
              const EmptyState(
                icon: Icons.calculate_outlined,
                title: 'Enter what you bought',
                message: 'Type how many you got and what you paid. You will see your cost for each item, '
                    'your profit, and prices you could sell them for.',
              )
            else ...[
              // ───────── cost hero ─────────
              Container(
                padding: EdgeInsets.all(context.gapMd * 1.25),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Brand.purple, Brand.deepPurple]),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Each item costs you', style: const TextStyle(color: Colors.white70)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(Money.format(calc.costEachCents.round()),
                        style: Theme.of(context)
                            .textTheme
                            .displaySmall
                            ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                  ),
                  SizedBox(height: context.gapXs),
                  Text(
                    '$sym${(calc.costEachCents / 100).toStringAsFixed(4)} exactly  •  paid ${Money.format(calc.totalCostCents)} for ${calc.qty}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  SizedBox(height: context.gapSm),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: context.gapSm * 1.5, vertical: context.gapXs * 1.5),
                    decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(99)),
                    child: Text('Break-even price: ${Money.format(calc.breakEvenCents)} each',
                        style: const TextStyle(color: Brand.gold, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
              SizedBox(height: context.gapLg),

              // ───────── suggestions ─────────
              Text('What to sell each for',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              Text('Margin = the part of each sale that is your profit.', style: Theme.of(context).textTheme.bodySmall),
              SizedBox(height: context.gapSm),
              AdaptiveGrid(minTileWidth: 150, children: [
                for (var i = 0; i < options.length; i++)
                  _OptionCard(
                    label: _labels[i],
                    result: options[i],
                    selected: _selected == i,
                    onTap: () => setState(() => _selected = i),
                  ),
              ]),
              SizedBox(height: context.gapMd),

              // ───────── your own price ─────────
              Card(
                child: Padding(
                  padding: EdgeInsets.all(context.gapMd),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('Try your own price',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    SizedBox(height: context.gapSm),
                    MoneyField(
                      controller: _custom,
                      label: 'Selling price (each)',
                      required: false,
                      onChanged: (t) {
                        final has = (Money.parse(t) ?? 0) > 0;
                        setState(() => _selected = has ? -1 : (_selected == -1 ? 1 : _selected));
                      },
                    ),
                    if (mine != null) ...[
                      SizedBox(height: context.gapSm),
                      _Breakdown(mine),
                    ],
                  ]),
                ),
              ),

              // ───────── bundles ─────────
              SizedBox(height: context.gapLg),
              Text('Bundle deals',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              Text(
                  'Selling a few together at a small discount can sell more. Based on '
                  '${Money.format(chosen!.priceCents)} each.',
                  style: Theme.of(context).textTheme.bodySmall),
              SizedBox(height: context.gapSm),
              Wrap(spacing: context.gapSm, children: [
                for (final d in const [0.0, 5.0, 10.0, 15.0])
                  ChoiceChip(
                    label: Text(d == 0 ? 'No discount' : '${d.toInt()}% off'),
                    selected: _discount == d,
                    onSelected: (_) => setState(() => _discount = d),
                  ),
              ]),
              SizedBox(height: context.gapSm),
              Card(
                child: Column(children: [
                  for (final n in _bundleCounts()) ...[
                    _BundleRow(calc.bundle(n, chosen.priceCents, _discount), each: chosen.priceCents),
                    if (n != _bundleCounts().last) const Divider(height: 1),
                  ]
                ]),
              ),
              if (widget.returnPrice) ...[
                SizedBox(height: context.gapLg),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(context, chosen!.priceCents),
                  icon: const Icon(Icons.check),
                  label: Text('Use ${Money.format(chosen.priceCents)} as the selling price'),
                ),
              ],
              SizedBox(height: context.gapMd),
              Text(
                'These prices come only from your cost. Compare with what other shops charge and with how fast the item sells.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              SizedBox(height: context.gapLg),
            ],
          ],
        ),
      ),
    );
  }

  List<int> _bundleCounts() {
    final counts = <int>{2, 3, 6};
    final per = int.tryParse(_perPack.text) ?? 0;
    if (_inPacks && per >= 2) counts.add(per);
    return counts.toList()..sort();
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({required this.label, required this.result, required this.selected, required this.onTap});
  final String label;
  final PriceResult result;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ok = result.totalProfitCents >= 0;
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: selected ? Brand.purple : Theme.of(context).colorScheme.outlineVariant, width: selected ? 2 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(context.gapMd),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700))),
              if (selected) const Icon(Icons.check_circle, color: Brand.purple, size: 18),
            ]),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(Money.format(result.priceCents),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            ),
            SizedBox(height: context.gapXs),
            Text('Profit each ${Money.format(result.profitEachCents.round())}', style: Theme.of(context).textTheme.bodySmall),
            Text('${result.marginPct.toStringAsFixed(0)}% margin', style: Theme.of(context).textTheme.bodySmall),
            SizedBox(height: context.gapSm),
            Text('On all ${result.qty}: ${Money.format(result.totalProfitCents)}',
                style: TextStyle(fontWeight: FontWeight.w800, color: ok ? Brand.ok : Brand.danger)),
          ]),
        ),
      ),
    );
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown(this.r);
  final PriceResult r;

  @override
  Widget build(BuildContext context) {
    Widget row(String k, String v, {Color? color, bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(k),
            Text(v, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, color: color)),
          ]),
        );
    final color = r.isLoss ? Brand.danger : Brand.ok;
    return Column(children: [
      if (r.isLoss)
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Brand.danger.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
          child: const Text('This is below your cost: you would lose money on every item.',
              style: TextStyle(color: Brand.danger, fontWeight: FontWeight.w700)),
        ),
      row('Profit on each item', Money.format(r.profitEachCents.round()), color: color, bold: true),
      row('Margin (of the selling price)', '${r.marginPct.toStringAsFixed(1)}%'),
      row('Markup (on top of cost)', '${r.markupPct.toStringAsFixed(1)}%'),
      row('If you sell all ${r.qty}', Money.format(r.revenueCents)),
      row('Your profit on all ${r.qty}', Money.format(r.totalProfitCents), color: color, bold: true),
    ]);
  }
}

class _BundleRow extends StatelessWidget {
  const _BundleRow(this.b, {required this.each});
  final BundleResult b;
  final int each;

  @override
  Widget build(BuildContext context) => ListTile(
        title: Text('${b.count} for ${Money.format(b.priceCents)}', style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(
          b.savesCents > 0
              ? 'Customer saves ${Money.format(b.savesCents)}  •  you make ${Money.format(b.profitCents.round())} (${b.marginPct.toStringAsFixed(0)}%)'
              : 'Same as buying one by one  •  you make ${Money.format(b.profitCents.round())} (${b.marginPct.toStringAsFixed(0)}%)',
        ),
        trailing: b.isLoss ? const Icon(Icons.warning_amber_rounded, color: Brand.danger) : null,
      );
}
