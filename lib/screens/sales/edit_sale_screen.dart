import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants.dart';
import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../data/sale_repository.dart';
import '../../models/customer.dart';
import '../../models/sale.dart';
import '../../models/sale_item.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/repositories.dart';
import '../../widgets/customer_picker.dart';
import '../../widgets/inputs.dart';
import '../products/product_picker.dart';

class _Line {
  _Line(this.productId, this.name, this.qty, this.price);
  final int productId;
  final String name;
  int qty;
  int price; // cents each
}

/// Fix a saved sale: change quantities or prices, remove or add items, change the customer or due date.
class EditSaleScreen extends ConsumerStatefulWidget {
  const EditSaleScreen({super.key, required this.saleId});
  final int saleId;

  @override
  ConsumerState<EditSaleScreen> createState() => _EditSaleScreenState();
}

class _EditSaleScreenState extends ConsumerState<EditSaleScreen> {
  final _lines = <_Line>[];
  Sale? _sale;
  Customer? _customer;
  DateTime? _due;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final sales = ref.read(saleRepoProvider);
    final products = ref.read(productRepoProvider);
    final sale = await sales.getById(widget.saleId);
    if (sale == null) return;
    final lines = <_Line>[];
    for (final it in await sales.itemsFor(widget.saleId)) {
      final p = await products.getById(it.productId);
      lines.add(_Line(it.productId, p?.displayName ?? 'Item', it.quantity, it.unitPrice));
    }
    final customer =
        sale.customerId == null ? null : await ref.read(customerRepoProvider).getById(sale.customerId!);
    if (!mounted) return;
    setState(() {
      _sale = sale;
      _lines.addAll(lines);
      _customer = customer;
      _due = sale.dueDate;
    });
  }

  int get _total => _lines.fold(0, (a, l) => a + l.qty * l.price);

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _addProduct() async {
    final p = await pickProduct(context, allowCreate: false);
    if (p == null) return;
    setState(() {
      final i = _lines.indexWhere((l) => l.productId == p.id);
      if (i >= 0) {
        _lines[i].qty++;
      } else {
        _lines.add(_Line(p.id!, p.displayName, 1, p.sellingPrice));
      }
    });
  }

  Future<void> _editLine(_Line l) async {
    final r = await showDialog<(int, int)>(context: context, builder: (_) => _LineDialog(l));
    if (r == null) return;
    setState(() {
      l.qty = r.$1;
      l.price = r.$2;
    });
  }

  Future<void> _save({bool allowOversell = false}) async {
    final sale = _sale!;
    if (_lines.isEmpty) {
      _msg('There are no items left. Go back and use "Cancel sale" instead.');
      return;
    }
    final paid = sale.amountPaid < _total ? sale.amountPaid : _total;
    if (_total > paid && _customer == null) {
      _msg('Choose the customer who owes the balance.');
      return;
    }
    setState(() => _saving = true);
    try {
      final giveBack = await ref.read(saleRepoProvider).updateSale(
            widget.saleId,
            items: [
              for (final l in _lines)
                SaleItem(productId: l.productId, quantity: l.qty, unitPrice: l.price, unitCost: 0)
            ],
            customerId: _customer?.id,
            dueDate: _due ?? DateTime.now().add(const Duration(days: defaultCreditDays)),
            allowOversell: allowOversell,
          );
      if (!mounted) return;
      if (giveBack > 0) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Give money back'),
            content: Text('The customer paid ${Money.format(giveBack)} more than the new total. '
                'Give it back to them. The sale now shows it as not received.'),
            actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
          ),
        );
      }
      if (!mounted) return;
      refreshInventory(ref);
      Navigator.pop(context, true);
    } on InsufficientStockException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      final force = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Not enough stock'),
          content: Text('$e\n\nSave anyway?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save anyway')),
          ],
        ),
      );
      if (force == true && mounted) await _save(allowOversell: true);
    } on ArgumentError catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _msg('${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final sale = _sale;
    if (sale == null) {
      return Scaffold(appBar: AppBar(title: const Text('Edit sale')), body: const Center(child: CircularProgressIndicator()));
    }
    final total = _total;
    final paid = sale.amountPaid < total ? sale.amountPaid : total;
    final balance = total - paid;
    final giveBack = sale.amountPaid - paid;
    return Scaffold(
      appBar: AppBar(title: Text('Edit sale #${widget.saleId}')),
      body: ContentWidth(
        maxWidth: 560,
        child: ListView(padding: context.pagePadding, children: [
          for (var i = 0; i < _lines.length; i++)
            Card(
              child: ListTile(
                title: Text(_lines[i].name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${_lines[i].qty} × ${Money.format(_lines[i].price)} = '
                    '${Money.format(_lines[i].qty * _lines[i].price)}\nTap to change'),
                isThreeLine: true,
                onTap: () => _editLine(_lines[i]),
                trailing: IconButton(
                  tooltip: 'Remove and return to stock',
                  icon: const Icon(Icons.delete_outline, color: Brand.danger),
                  onPressed: () => setState(() => _lines.removeAt(i)),
                ),
              ),
            ),
          OutlinedButton.icon(onPressed: _addProduct, icon: const Icon(Icons.add), label: const Text('Add product')),
          SizedBox(height: context.gapMd),
          Card(
            child: ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(_customer?.name ?? 'Walk-in (no customer)'),
              subtitle: const Text('Tap to change the customer'),
              onTap: () async {
                final c = await pickCustomer(context);
                if (c != null) setState(() => _customer = c);
              },
            ),
          ),
          if (balance > 0)
            Card(
              child: ListTile(
                leading: const Icon(Icons.event_outlined),
                title: Text('Pay by ${DateFormat('d MMM y').format(_due ?? DateTime.now().add(const Duration(days: defaultCreditDays)))}'),
                subtitle: const Text('Tap to change the date'),
                onTap: () async {
                  final now = DateTime.now();
                  final initial = _due ?? now.add(const Duration(days: defaultCreditDays));
                  final d = await showDatePicker(
                    context: context,
                    initialDate: initial,
                    firstDate: initial.isBefore(now) ? initial : now,
                    lastDate: now.add(const Duration(days: 730)),
                  );
                  if (d != null) setState(() => _due = d);
                },
              ),
            ),
          SizedBox(height: context.gapMd),
          _row('New total', Money.format(total)),
          _row('Already paid', Money.format(sale.amountPaid)),
          if (balance > 0) _row('Balance owing', Money.format(balance), color: Brand.danger),
          if (giveBack > 0) _row('Give back to customer', Money.format(giveBack), color: Brand.danger),
          SizedBox(height: context.gapLg),
          FilledButton.icon(
            onPressed: _saving ? null : () => _save(),
            icon: const Icon(Icons.check),
            label: const Text('Save changes'),
          ),
        ]),
      ),
    );
  }

  Widget _row(String k, String v, {Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(k),
          Text(v, style: TextStyle(fontWeight: FontWeight.w800, color: color)),
        ]),
      );
}

/// Owns its text controllers, so they are only disposed once the dialog is gone.
class _LineDialog extends StatefulWidget {
  const _LineDialog(this.line);
  final _Line line;

  @override
  State<_LineDialog> createState() => _LineDialogState();
}

class _LineDialogState extends State<_LineDialog> {
  late final _qty = TextEditingController(text: '${widget.line.qty}');
  late final _price = TextEditingController(text: centsToText(widget.line.price));

  @override
  void dispose() {
    _qty.dispose();
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.line.name),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: _qty,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Quantity')),
            const SizedBox(height: 12),
            TextField(
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'Price each', prefixText: '${Money.symbol} ')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () {
              final q = int.tryParse(_qty.text.trim()) ?? 0;
              final price = Money.parse(_price.text);
              if (q > 0 && price != null) Navigator.pop(context, (q, price));
            },
            child: const Text('OK'),
          ),
        ],
      );
}
