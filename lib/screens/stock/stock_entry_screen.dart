import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../data/product_repository.dart';
import '../../models/product.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/repositories.dart';
import '../../widgets/common.dart';
import '../../widgets/inputs.dart';
import '../products/product_picker.dart';

class _Line {
  _Line(this.product)
      : qty = 1,
        cost = product.costPrice;
  final Product product;
  int qty;
  int cost; // cents per unit
}

/// Receive stock: add many product lines at once, then save in one go.
/// Example: 20 × Roll-on, 12 × Perfume 50ml, 30 × Foam bath.
class StockEntryScreen extends ConsumerStatefulWidget {
  const StockEntryScreen({super.key});

  @override
  ConsumerState<StockEntryScreen> createState() => _StockEntryScreenState();
}

class _StockEntryScreenState extends ConsumerState<StockEntryScreen> {
  final _lines = <_Line>[];
  final _supplier = TextEditingController();
  bool _saving = false;

  int get _units => _lines.fold(0, (s, l) => s + l.qty);
  int get _total => _lines.fold(0, (s, l) => s + l.qty * l.cost);

  @override
  void dispose() {
    _supplier.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final p = await pickProduct(context);
    if (p == null) return;
    setState(() {
      final existing = _lines.where((l) => l.product.id == p.id);
      if (existing.isNotEmpty) {
        existing.first.qty++;
      } else {
        _lines.add(_Line(p));
      }
    });
  }

  Future<void> _save() async {
    if (_lines.isEmpty) return;
    setState(() => _saving = true);
    final supplier = _supplier.text.trim();
    await ref.read(productRepoProvider).receiveStock(
          [for (final l in _lines) StockEntryLine(l.product.id!, l.qty, l.cost)],
          note: supplier.isEmpty ? 'Stock entry' : 'Stock entry – $supplier',
        );
    refreshInventory(ref);
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Stock added: $_units items across ${_lines.length} products')));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Stock entry')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _add,
          icon: const Icon(Icons.add),
          label: const Text('Add product'),
        ),
        bottomNavigationBar: _lines.isEmpty
            ? null
            : SafeArea(
                child: Container(
                  color: Colors.white,
                  padding: EdgeInsets.all(context.gapMd),
                  child: ContentWidth(
                    child: Row(children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('$_units items • ${_lines.length} products',
                                style: Theme.of(context).textTheme.bodySmall),
                            Text(Money.format(_total),
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                      SizedBox(width: context.gapMd),
                      Expanded(
                        child: FilledButton(
                          onPressed: _saving ? null : _save,
                          child: const Text('Save stock'),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
        body: ContentWidth(
          child: _lines.isEmpty
              ? EmptyState(
                  icon: Icons.playlist_add,
                  title: 'Capture your stock',
                  message: 'Got 20 roll-ons? Tap "Add product", pick Roll-on and set the '
                      'quantity to 20. Add a line for every product you received, then Save.',
                  action: FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size(200, 52)),
                    onPressed: _add,
                    icon: const Icon(Icons.add),
                    label: const Text('Add product'),
                  ),
                )
              : ListView(
                  padding: EdgeInsets.fromLTRB(
                      context.gapMd, context.gapMd, context.gapMd, context.gapXl * 3),
                  children: [
                    TextField(
                      controller: _supplier,
                      decoration: const InputDecoration(
                          labelText: 'Supplier / note (optional)',
                          prefixIcon: Icon(Icons.local_shipping_outlined)),
                    ),
                    SizedBox(height: context.gapMd),
                    for (var i = 0; i < _lines.length; i++) ...[
                      _LineCard(
                        key: ValueKey(_lines[i].product.id),
                        line: _lines[i],
                        onChanged: () => setState(() {}),
                        onRemove: () => setState(() => _lines.removeAt(i)),
                      ),
                      SizedBox(height: context.gapSm),
                    ],
                  ],
                ),
        ),
      );
}

class _LineCard extends StatefulWidget {
  const _LineCard({super.key, required this.line, required this.onChanged, required this.onRemove});
  final _Line line;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  State<_LineCard> createState() => _LineCardState();
}

class _LineCardState extends State<_LineCard> {
  late final _cost = TextEditingController(text: centsToText(widget.line.cost));

  @override
  void dispose() {
    _cost.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.line;
    final p = l.product;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(context.gapMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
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
                          if (p.sizeOrVariant != null && p.sizeOrVariant!.isNotEmpty)
                            p.sizeOrVariant!,
                          'Now ${p.quantityInStock} → ${p.quantityInStock + l.qty}',
                        ].join(' • '),
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              IconButton(
                  tooltip: 'Remove line',
                  onPressed: widget.onRemove,
                  icon: const Icon(Icons.close, color: Brand.danger)),
            ]),
            SizedBox(height: context.gapSm),
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(
                flex: 5,
                child: QtyStepper(
                  value: l.qty,
                  onChanged: (v) {
                    l.qty = v;
                    widget.onChanged();
                  },
                ),
              ),
              SizedBox(width: context.gapMd),
              Expanded(
                flex: 4,
                child: MoneyField(
                  controller: _cost,
                  label: 'Cost each',
                  onChanged: (t) {
                    l.cost = Money.parse(t) ?? 0;
                    widget.onChanged();
                  },
                ),
              ),
            ]),
            SizedBox(height: context.gapSm),
            Align(
              alignment: Alignment.centerRight,
              child: Text('Line total ${Money.format(l.qty * l.cost)}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}
