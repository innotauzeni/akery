import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:intl/intl.dart';

import '../../core/constants.dart';
import '../../core/currency.dart';
import '../../data/supplier_repository.dart';
import '../../models/supplier.dart';
import '../../providers/settings_providers.dart';
import '../../providers/supplier_providers.dart';
import '../../widgets/supplier_picker.dart';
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
      : inPacks = product.hasPack,
        qty = 1,
        cost = product.hasPack
            ? (product.packCost ?? product.costPrice * product.packSize)
            : product.costPrice;
  final Product product;

  /// Counting and pricing by the pack (case, carton...) instead of by single items.
  bool inPacks;
  int qty; // packs when [inPacks], otherwise single items
  int cost; // cents per pack when [inPacks], otherwise per item

  /// Single items received: 9 cases of 12 = 108.
  int get items => inPacks ? qty * product.packSize : qty;

  /// Cost of one item, worked out from the pack cost when bought by the pack.
  int get costEach => inPacks ? Product.costEach(cost, product.packSize) : cost;

  int get total => qty * cost;
}

/// Receive stock: add many product lines at once, then save in one go.
/// Example: 20 × Roll-on, 12 × Perfume 50ml, 30 × Foam bath.
class StockEntryScreen extends ConsumerStatefulWidget {
  const StockEntryScreen({super.key, this.suggested = const []});

  /// Products (and how many single items) to start the list with, e.g. from Smart restock.
  final List<({Product product, int items})> suggested;

  @override
  ConsumerState<StockEntryScreen> createState() => _StockEntryScreenState();
}

class _StockEntryScreenState extends ConsumerState<StockEntryScreen> {
  final _lines = <_Line>[];
  final _supplier = TextEditingController();
  final _paidNow = TextEditingController(text: '0');
  int? _supplierId; // chosen supplier (the bill is recorded against them)
  bool _owe = false; // not paid in full yet
  DateTime? _due;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final s in widget.suggested) {
      if (s.items <= 0) continue;
      final l = _Line(s.product);
      l.qty = l.inPacks ? (s.items + s.product.packSize - 1) ~/ s.product.packSize : s.items;
      _lines.add(l);
    }
  }

  int get _units => _lines.fold(0, (s, l) => s + l.items);
  int get _total => _lines.fold(0, (s, l) => s + l.total);

  @override
  void dispose() {
    _supplier.dispose();
    _paidNow.dispose();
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
    final total = _total;
    final paid = _owe ? (Money.parse(_paidNow.text) ?? 0) : total;
    if (paid > total) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('"Paid now" is more than the total.')));
      return;
    }
    setState(() => _saving = true);
    // not paid and no supplier chosen: keep the debt under a placeholder supplier the owner can rename later
    var supplierId = _supplierId;
    if (supplierId == null && _owe && paid < total) {
      supplierId = await ref.read(supplierRepoProvider).unknownSupplierId();
    }
    var supplier = _supplier.text.trim();
    final bySupplier = _supplierId == null
        ? null
        : ref.read(suppliersProvider).valueOrNull?.where((s) => s.supplier.id == _supplierId).firstOrNull?.supplier;
    if (bySupplier != null) supplier = supplier.isEmpty ? bySupplier.name : '${bySupplier.name} ($supplier)';
    final days = ref.read(appSettingsProvider).valueOrNull?.creditDays ?? defaultCreditDays;
    await ref.read(productRepoProvider).receiveStock(
          [
            for (final l in _lines)
              StockEntryLine(l.product.id!, l.items, l.costEach, packCost: l.inPacks ? l.cost : null)
          ],
          note: supplier.isEmpty ? 'Stock entry' : 'Stock entry – $supplier',
          alsoInTxn: supplierId == null || total <= 0
              ? null
              : (txn) async {
                  await SupplierRepository.insertBillInTxn(
                    txn,
                    SupplierBill(
                      supplierId: supplierId!,
                      date: DateTime.now(),
                      total: total,
                      paid: paid,
                      dueDate: paid < total ? (_due ?? DateTime.now().add(Duration(days: days))) : null,
                      note: 'Stock entry: $_units items',
                    ),
                  );
                },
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
                    SupplierPicker(
                      value: _supplierId,
                      onChanged: (id) => setState(() {
                        _supplierId = id;
                      }),
                    ),
                    SizedBox(height: context.gapSm),
                    TextField(
                      controller: _supplier,
                      decoration: const InputDecoration(
                          labelText: 'Note (optional)', prefixIcon: Icon(Icons.notes_outlined)),
                    ),
                    ...[
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('I have not paid all of it yet'),
                        subtitle: Text(_owe
                            ? (_supplierId == null ? 'The rest is saved as money you owe an "Unknown supplier".' : 'The rest is saved as money you owe this supplier.')
                            : 'Saved as fully paid (${Money.format(_total)}).'),
                        value: _owe,
                        onChanged: (v) => setState(() => _owe = v),
                      ),
                      if (_owe) ...[
                        MoneyField(
                            controller: _paidNow,
                            label: 'Paid now (0 if nothing)',
                            required: false,
                            onChanged: (_) => setState(() {})),
                        Builder(builder: (context) {
                          final paid = Money.parse(_paidNow.text) ?? 0;
                          final days = ref.watch(appSettingsProvider).valueOrNull?.creditDays ?? defaultCreditDays;
                          final due = _due ?? DateTime.now().add(Duration(days: days));
                          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Padding(
                              padding: EdgeInsets.only(top: context.gapXs),
                              child: Text(
                                paid > _total
                                    ? 'Paid now is more than the total.'
                                    : 'You will still owe ${Money.format(_total - paid)}',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: paid > _total ? Theme.of(context).colorScheme.error : null),
                              ),
                            ),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.event_outlined),
                              title: Text('Pay by ${DateFormat('d MMM y').format(due)}'),
                              subtitle: const Text('Tap to change the date'),
                              onTap: () async {
                                final now = DateTime.now();
                                final d = await showDatePicker(
                                  context: context,
                                  initialDate: due,
                                  firstDate: DateTime(now.year, now.month, now.day),
                                  lastDate: now.add(const Duration(days: 730)),
                                );
                                if (d != null) setState(() => _due = d);
                              },
                            ),
                          ]);
                        }),
                      ],
                    ],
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

  /// Switching between "by the case" and "by item" changes what the cost field means,
  /// so the field is reset to the product's known cost for that unit.
  void _switchTo(bool packs) {
    final l = widget.line;
    final p = l.product;
    if (l.inPacks == packs) return;
    setState(() {
      l.inPacks = packs;
      l.cost = packs ? (p.packCost ?? p.costPrice * p.packSize) : p.costPrice;
      _cost.text = centsToText(l.cost);
    });
    widget.onChanged();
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
                          'Now ${p.quantityInStock} → ${p.quantityInStock + l.items}',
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
            if (p.hasPack) ...[
              SizedBox(height: context.gapSm),
              Wrap(spacing: context.gapSm, children: [
                ChoiceChip(
                  label: Text('By ${p.packLabel} (${p.packSize})'),
                  selected: l.inPacks,
                  onSelected: (_) => _switchTo(true),
                ),
                ChoiceChip(
                  label: Text('By ${p.unit}'),
                  selected: !l.inPacks,
                  onSelected: (_) => _switchTo(false),
                ),
              ]),
            ],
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
                  label: l.inPacks ? 'Cost per ${p.packLabel}' : 'Cost each',
                  onChanged: (t) {
                    l.cost = Money.parse(t) ?? 0;
                    widget.onChanged();
                  },
                ),
              ),
            ]),
            SizedBox(height: context.gapSm),
            if (l.inPacks)
              Text('${l.qty} ${pluralize(p.packLabel, l.qty)} = ${l.items} items  •  '
                  '${Money.format(l.costEach)} each',
                  style: Theme.of(context).textTheme.bodySmall),
            Align(
              alignment: Alignment.centerRight,
              child: Text('Line total ${Money.format(l.total)}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}
