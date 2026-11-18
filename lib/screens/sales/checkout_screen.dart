import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/calc.dart';
import '../../core/constants.dart';
import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../data/sale_repository.dart';
import '../../data/settings_repository.dart';
import '../../models/customer.dart';
import '../../models/sale.dart';
import '../../models/sale_item.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/repositories.dart';
import '../../providers/sales_providers.dart';
import '../../widgets/customer_picker.dart';
import '../../widgets/inputs.dart';
import 'receipt_screen.dart';

/// Review the cart, choose how the customer pays, save the sale.
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  PaymentType _type = PaymentType.cash;
  final _paid = TextEditingController();
  String _method = 'cash';
  Customer? _customer;
  DateTime _due = DateTime.now().add(const Duration(days: defaultCreditDays));
  bool _dueTouched = false;
  bool _override = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    ref.read(settingsRepoProvider).get(SK.creditDays).then((v) {
      final days = int.tryParse(v ?? '');
      if (days != null && !_dueTouched && mounted) {
        setState(() => _due = DateTime.now().add(Duration(days: days)));
      }
    });
  }

  @override
  void dispose() {
    _paid.dispose();
    super.dispose();
  }

  int _paidAmount(int total) => switch (_type) {
        PaymentType.cash => total,
        PaymentType.credit => 0,
        PaymentType.partial => (Money.parse(_paid.text) ?? 0).clamp(0, total),
      };

  Future<void> _pickDue() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _due,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) {
      setState(() {
        _due = d;
        _dueTouched = true;
      });
    }
  }

  Future<void> _save(int total, List<CartLine> cart) async {
    final paid = _paidAmount(total);
    final balance = Calc.balance(total, paid);
    setState(() => _error = null);

    if (_type == PaymentType.partial) {
      final typed = Money.parse(_paid.text) ?? 0;
      if (typed <= 0 || typed >= total) {
        setState(() => _error = 'Enter an amount paid that is more than 0 and less than the total.');
        return;
      }
    }
    if (balance > 0 && _customer == null) {
      setState(() => _error = 'Choose a customer – a balance is owing.');
      return;
    }

    setState(() => _saving = true);
    final now = DateTime.now();
    final sale = Sale(
      customerId: _customer?.id,
      date: now,
      totalAmount: total,
      amountPaid: paid,
      balanceDue: balance,
      paymentType: Calc.paymentType(total, paid),
      dueDate: balance > 0 ? _due : null,
      status: Calc.status(balanceDue: balance, dueDate: balance > 0 ? _due : null),
    );
    final items = [
      for (final l in cart)
        SaleItem(
          productId: l.product.id!,
          quantity: l.qty,
          unitPrice: l.product.sellingPrice,
          unitCost: l.product.costPrice, // copied now so profit stays correct
        ),
    ];
    try {
      final id = await ref
          .read(saleRepoProvider)
          .createSale(sale, items, allowOversell: _override, paymentMethod: _method);
      ref.read(cartProvider.notifier).clear();
      refreshInventory(ref);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => ReceiptScreen(saleId: id)));
    } on InsufficientStockException catch (e) {
      setState(() {
        _saving = false;
        _error = '$e. Turn on "Sell anyway" to continue.';
      });
    } catch (e) {
      setState(() {
        _saving = false;
        _error = 'Could not save the sale: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final total = ref.watch(cartTotalProvider);
    final stock = {
      for (final p in ref.watch(allProductsProvider).valueOrNull ?? const []) p.id!: p.quantityInStock
    };
    final paid = _paidAmount(total);
    final balance = Calc.balance(total, paid);
    final shortages = [
      for (final l in cart)
        if (l.qty > (stock[l.product.id] ?? l.product.quantityInStock)) l
    ];
    final blockedByStock = shortages.isNotEmpty && !_override;
    final gap = SizedBox(height: context.gapMd);

    if (cart.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: const Center(child: Text('The cart is empty.')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      bottomNavigationBar: SafeArea(
        child: Container(
          color: Colors.white,
          padding: EdgeInsets.all(context.gapMd),
          child: ContentWidth(
            child: FilledButton.icon(
              onPressed: (_saving || blockedByStock) ? null : () => _save(total, cart),
              icon: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check_circle_outline),
              label: Text('Complete sale • ${Money.format(total)}'),
            ),
          ),
        ),
      ),
      body: ContentWidth(
        child: ListView(
          padding: context.pagePadding,
          children: [
            // ---- items ----
            for (final l in cart) ...[
              _CartCard(line: l, stock: stock[l.product.id] ?? l.product.quantityInStock),
              SizedBox(height: context.gapSm),
            ],
            if (shortages.isNotEmpty)
              Card(
                color: Brand.warn.withValues(alpha: 0.1),
                child: SwitchListTile(
                  value: _override,
                  onChanged: (v) => setState(() => _override = v),
                  title: const Text('Sell anyway'),
                  subtitle: const Text('Some items are more than the stock on record.'),
                ),
              ),
            gap,
            // ---- payment ----
            Text('How is the customer paying?',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            SizedBox(height: context.gapSm),
            SegmentedButton<PaymentType>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: PaymentType.cash, label: Text('Paid in full')),
                ButtonSegment(value: PaymentType.partial, label: Text('Part pay')),
                ButtonSegment(value: PaymentType.credit, label: Text('Credit')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() {
                _type = s.first;
                _error = null;
              }),
            ),
            gap,
            if (_type == PaymentType.partial)
              MoneyField(
                  controller: _paid,
                  label: 'Amount paid now',
                  onChanged: (_) => setState(() {})),
            if (paid > 0) ...[
              SizedBox(height: context.gapSm),
              Wrap(spacing: context.gapSm, children: [
                for (final m in paymentMethods)
                  ChoiceChip(
                      label: Text(m[0].toUpperCase() + m.substring(1)),
                      selected: _method == m,
                      onSelected: (_) => setState(() => _method = m)),
              ]),
            ],
            gap,
            // ---- customer ----
            Card(
              child: ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(_customer?.name ??
                    (balance > 0 ? 'Choose customer (required)' : 'Customer (optional)')),
                subtitle: _customer?.phone == null ? null : Text(_customer!.phone!),
                trailing: _customer == null
                    ? const Icon(Icons.chevron_right)
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _customer = null)),
                onTap: () async {
                  final c = await pickCustomer(context);
                  if (c != null) setState(() => _customer = c);
                },
              ),
            ),
            if (balance > 0) ...[
              SizedBox(height: context.gapSm),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.event_outlined),
                  title: const Text('Payment due date'),
                  subtitle: Text(DateFormat('EEE, d MMM y').format(_due)),
                  trailing: const Icon(Icons.edit_calendar_outlined),
                  onTap: _pickDue,
                ),
              ),
            ],
            gap,
            // ---- summary ----
            Card(
              child: Padding(
                padding: EdgeInsets.all(context.gapMd),
                child: Column(children: [
                  _row(context, 'Total', Money.format(total), bold: true),
                  _row(context, 'Paid now', Money.format(paid)),
                  _row(context, 'Balance owing', Money.format(balance),
                      color: balance > 0 ? Brand.danger : Brand.ok, bold: true),
                ]),
              ),
            ),
            if (_error != null) ...[
              SizedBox(height: context.gapSm),
              Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                  textAlign: TextAlign.center),
            ],
            SizedBox(height: context.gapMd),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, String k, String v, {Color? color, bool bold = false}) {
    final style = Theme.of(context)
        .textTheme
        .titleMedium
        ?.copyWith(color: color, fontWeight: bold ? FontWeight.w800 : FontWeight.w500);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [Text(k, style: style), Text(v, style: style)]),
    );
  }
}

class _CartCard extends ConsumerWidget {
  const _CartCard({required this.line, required this.stock});
  final CartLine line;
  final int stock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = line.product;
    final short = line.qty > stock;
    final cart = ref.read(cartProvider.notifier);
    return Card(
      child: Padding(
        padding: EdgeInsets.all(context.gapMd),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(
                  p.sizeOrVariant == null || p.sizeOrVariant!.isEmpty
                      ? p.name
                      : '${p.name} • ${p.sizeOrVariant}',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
            ),
            IconButton(
                tooltip: 'Remove',
                onPressed: () => cart.remove(p),
                icon: const Icon(Icons.close, color: Brand.danger)),
          ]),
          Text('${Money.format(p.sellingPrice)} each',
              style: Theme.of(context).textTheme.bodySmall),
          SizedBox(height: context.gapSm),
          Row(children: [
            Expanded(
              flex: 3,
              child: QtyStepper(value: line.qty, onChanged: (v) => cart.setQty(p, v)),
            ),
            SizedBox(width: context.gapMd),
            Expanded(
              flex: 2,
              child: Text(Money.format(line.total),
                  textAlign: TextAlign.end,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
            ),
          ]),
          if (short)
            Padding(
              padding: EdgeInsets.only(top: context.gapSm),
              child: Text(stock <= 0 ? 'Out of stock' : 'Only $stock in stock',
                  style: const TextStyle(color: Brand.danger, fontWeight: FontWeight.w600)),
            ),
        ]),
      ),
    );
  }
}
