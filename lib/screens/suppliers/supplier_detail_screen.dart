import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../data/supplier_repository.dart';
import '../../models/supplier.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/supplier_providers.dart';
import '../../widgets/payment_dialog.dart';
import 'supplier_bill_form_screen.dart';
import 'supplier_form_screen.dart';

final _supplierProvider = FutureProvider.autoDispose.family<Supplier?, int>((ref, id) {
  ref.watch(inventoryVersionProvider);
  return ref.read(supplierRepoProvider).getById(id);
});

/// One supplier: what you owe, every purchase, and the payments you made.
class SupplierDetailScreen extends ConsumerWidget {
  const SupplierDetailScreen({super.key, required this.supplierId});
  final int supplierId;

  static final _day = DateFormat('d MMM y');

  void _msg(BuildContext c, String t) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _payBill(BuildContext context, WidgetRef ref, SupplierBill b) async {
    final r = await askPayment(context, title: 'Pay supplier', balance: b.balance);
    if (r == null) return;
    try {
      await ref.read(supplierRepoProvider).payBill(b.id!, r.$1, method: r.$2);
      refreshInventory(ref);
    } on SupplierException catch (e) {
      if (context.mounted) _msg(context, e.message);
    }
  }

  Future<void> _paySupplier(BuildContext context, WidgetRef ref, int owing) async {
    final r = await askPayment(context, title: 'Pay supplier', balance: owing);
    if (r == null) return;
    try {
      await ref.read(supplierRepoProvider).paySupplier(supplierId, r.$1, method: r.$2);
      refreshInventory(ref);
      if (context.mounted) _msg(context, 'Payment saved. The oldest purchases are settled first.');
    } on SupplierException catch (e) {
      if (context.mounted) _msg(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final supplier = ref.watch(_supplierProvider(supplierId)).valueOrNull;
    final bills = ref.watch(supplierBillsProvider(supplierId));
    final payments = ref.watch(supplierPaymentsProvider(supplierId)).valueOrNull ?? const [];
    final owing = bills.valueOrNull?.fold<int>(0, (a, b) => a + b.balance) ?? 0;
    final t = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(supplier?.name ?? 'Supplier'),
        actions: [
          if (supplier != null)
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'edit') {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => SupplierFormScreen(supplier: supplier)));
                } else if (v == 'delete') {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Delete this supplier?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
                      ],
                    ),
                  );
                  if (ok != true) return;
                  try {
                    await ref.read(supplierRepoProvider).delete(supplierId);
                    refreshInventory(ref);
                    if (context.mounted) Navigator.pop(context);
                  } on SupplierException catch (e) {
                    if (context.mounted) _msg(context, e.message);
                  }
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
        ],
      ),
      floatingActionButton: supplier == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => SupplierBillFormScreen(supplier: supplier))),
              icon: const Icon(Icons.add),
              label: const Text('Add purchase'),
            ),
      body: ContentWidth(
        child: ListView(
          padding: EdgeInsets.fromLTRB(context.gapMd, context.gapMd, context.gapMd, context.gapXl * 3),
          children: [
            Card(
              child: Padding(
                padding: EdgeInsets.all(context.gapMd),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('You owe', style: t.labelLarge),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(Money.format(owing),
                        style: t.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800, color: owing > 0 ? Brand.danger : Brand.ok)),
                  ),
                  if (supplier?.phone != null) ...[
                    SizedBox(height: context.gapXs),
                    Row(children: [
                      const Icon(Icons.phone_outlined, size: 18),
                      const SizedBox(width: 6),
                      Expanded(child: Text(supplier!.phone!)),
                      IconButton(
                        tooltip: 'Call',
                        icon: const Icon(Icons.call_outlined),
                        onPressed: () => launchUrl(Uri(scheme: 'tel', path: supplier.phone!.replaceAll(' ', ''))),
                      ),
                    ]),
                  ],
                  if (supplier?.notes != null) Text(supplier!.notes!, style: t.bodySmall),
                  if (owing > 0) ...[
                    SizedBox(height: context.gapSm),
                    FilledButton.icon(
                      onPressed: () => _paySupplier(context, ref, owing),
                      icon: const Icon(Icons.payments_outlined),
                      label: const Text('Pay supplier'),
                    ),
                  ],
                ]),
              ),
            ),
            SizedBox(height: context.gapMd),
            Text('Purchases', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            SizedBox(height: context.gapXs),
            bills.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Text('Could not load: $e'),
              data: (list) => list.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text('Nothing bought yet. Use Stock entry and choose this supplier, or tap Add purchase.'),
                    )
                  : Column(children: [
                      for (final b in list)
                        Card(
                          child: ListTile(
                            title: Text('${Money.format(b.total)}  •  ${_day.format(b.date)}',
                                style: const TextStyle(fontWeight: FontWeight.w800)),
                            subtitle: Text([
                              if (b.note != null) b.note!,
                              if (b.isPaid)
                                'Paid in full'
                              else
                                'Paid ${Money.format(b.paid)}, owing ${Money.format(b.balance)}'
                                    '${b.dueDate == null ? '' : ', due ${_day.format(b.dueDate!)}'}',
                            ].join('\n')),
                            isThreeLine: b.note != null,
                            trailing: b.isPaid
                                ? const Icon(Icons.check_circle, color: Brand.ok)
                                : TextButton(
                                    onPressed: () => _payBill(context, ref, b),
                                    child: Text(b.isOverdue() ? 'Overdue\nPay' : 'Pay', textAlign: TextAlign.center,
                                        style: TextStyle(color: b.isOverdue() ? Brand.danger : null)),
                                  ),
                          ),
                        ),
                    ]),
            ),
            if (payments.isNotEmpty) ...[
              SizedBox(height: context.gapMd),
              Text('Payments you made', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              SizedBox(height: context.gapXs),
              for (final p in payments)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.north_east, size: 18),
                  title: Text(Money.format(p.amount)),
                  subtitle: Text('${_day.format(p.date)}  •  ${p.method}'),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
