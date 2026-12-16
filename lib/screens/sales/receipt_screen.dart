import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../models/payment.dart';
import '../../providers/auth_provider.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/repositories.dart';
import '../../providers/sales_providers.dart';
import '../../widgets/inputs.dart';
import '../../widgets/payment_dialog.dart';
import 'edit_sale_screen.dart';

/// Receipt for a saved sale, with send-by WhatsApp / SMS / email.
class ReceiptScreen extends ConsumerWidget {
  const ReceiptScreen({super.key, required this.saleId});
  final int saleId;

  Future<String?> _ask(BuildContext context, String label, TextInputType type) async {
    final c = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(label),
        content: TextField(controller: c, autofocus: true, keyboardType: type),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
              onPressed: () => Navigator.pop(ctx, c.text.trim()),
              child: const Text('OK')),
        ],
      ),
    );
    disposeAfterRoute([c]);
    return (v == null || v.isEmpty) ? null : v;
  }

  Future<void> _send(BuildContext context, WidgetRef ref, ReceiptData r, String channel) async {
    final msg = ref.read(messagingProvider);
    final c = r.customer;
    var ok = true;
    if (channel == 'email') {
      final to = c?.email ?? await _ask(context, 'Customer email', TextInputType.emailAddress);
      if (to == null) return;
      ok = await msg.email(to, 'Receipt #${r.sale.id} – ${r.shopName}', r.text);
    } else {
      final number = (channel == 'whatsapp' ? c?.effectiveWhatsapp : c?.phone) ??
          await _ask(context, 'Phone number (with country code)', TextInputType.phone);
      if (number == null) return;
      ok = channel == 'whatsapp'
          ? await msg.whatsapp(number, r.text)
          : await msg.sms(number, r.text);
    }
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(channel == 'sms'
              ? 'Could not open the SMS app.'
              : 'Could not open ${channel == 'whatsapp' ? 'WhatsApp' : 'email'}. '
                  'Check the app is installed and you are online.')));
    }
  }

  Future<void> _cancelSale(BuildContext context, WidgetRef ref, ReceiptData r) async {
    final s = r.sale;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.isOpening ? 'Delete this balance?' : 'Cancel sale #${s.id}?'),
        content: Text([
          if (!s.isOpening) 'The items go back into stock and the sale is removed from your totals.',
          if (s.balanceDue > 0) 'The customer will no longer owe ${Money.format(s.balanceDue)} for it.',
          if (s.amountPaid > 0) 'Give back the ${Money.format(s.amountPaid)} already paid; the payment records are removed.',
          'This cannot be undone.',
        ].join('\n\n')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep it')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Brand.danger, minimumSize: const Size(96, 44)),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(s.isOpening ? 'Delete' : 'Cancel sale')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final version = ref.read(inventoryVersionProvider.notifier);
    try {
      await ref.read(saleRepoProvider).delete(s.id!);
      navigator.pop();
      version.state++;
      messenger.showSnackBar(SnackBar(content: Text(s.isOpening ? 'Balance deleted.' : 'Sale cancelled. Stock returned.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not cancel the sale: $e')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(receiptProvider(saleId));
    return Scaffold(
      appBar: AppBar(
        title: Text('Receipt #$saleId'),
        automaticallyImplyLeading: false,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done', style: TextStyle(color: Colors.white, fontSize: 16)),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (r) {
          final s = r.sale;
          return ContentWidth(
            maxWidth: 560,
            child: ListView(
              padding: context.pagePadding,
              children: [
                Card(
                  child: Padding(
                    padding: EdgeInsets.all(context.gapMd * 1.25),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      const Icon(Icons.check_circle, color: Brand.ok, size: 48),
                      SizedBox(height: context.gapSm),
                      Text('Receipt',
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      Text(r.shopName, textAlign: TextAlign.center),
                      Text(DateFormat('d MMM y, HH:mm').format(s.date),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall),
                      if (r.customer != null)
                        Text('Customer: ${r.customer!.name}', textAlign: TextAlign.center),
                      const Divider(),
                      for (final l in r.lines)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(children: [
                            Expanded(child: Text('${l.name}  ×${l.qty}')),
                            Text(Money.format(l.total)),
                          ]),
                        ),
                      const Divider(),
                      _row(context, 'Total', Money.format(s.totalAmount), bold: true),
                      _row(context, 'Paid', Money.format(s.amountPaid)),
                      if (s.balanceDue > 0) ...[
                        _row(context, 'Balance due', Money.format(s.balanceDue),
                            color: Brand.danger, bold: true),
                        if (s.dueDate != null)
                          _row(context, 'Due date', DateFormat('d MMM y').format(s.dueDate!)),
                      ],
                    ]),
                  ),
                ),
                if (s.balanceDue > 0) ...[
                  SizedBox(height: context.gapMd),
                  FilledButton.icon(
                    onPressed: () async {
                      final res = await askPayment(context,
                          title: 'Record payment', balance: s.balanceDue);
                      if (res == null) return;
                      try {
                        await ref.read(paymentRepoProvider).addPayment(Payment(
                            saleId: s.id!,
                            customerId: s.customerId,
                            amount: res.$1,
                            date: DateTime.now(),
                            method: res.$2));
                        refreshInventory(ref);
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text('$e')));
                        }
                      }
                    },
                    icon: const Icon(Icons.payments_outlined),
                    label: const Text('Record payment'),
                  ),
                ],
                if (r.payments.isNotEmpty) ...[
                  SizedBox(height: context.gapMd),
                  Card(
                    child: Column(children: [
                      for (var i = 0; i < r.payments.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        ListTile(
                          dense: true,
                          leading: const Icon(Icons.south_west, color: Brand.ok),
                          title: Text(Money.format(r.payments[i].amount),
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                              '${DateFormat('d MMM y, HH:mm').format(r.payments[i].date)} • ${r.payments[i].method}'),
                        ),
                      ]
                    ]),
                  ),
                ],
                SizedBox(height: context.gapMd),
                Text('Send receipt',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
                SizedBox(height: context.gapSm),
                Wrap(
                  spacing: context.gapSm,
                  runSpacing: context.gapSm,
                  children: [
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                      onPressed: () => _send(context, ref, r, 'whatsapp'),
                      icon: const Icon(Icons.chat),
                      label: const Text('WhatsApp'),
                    ),
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                      onPressed: () => _send(context, ref, r, 'sms'),
                      icon: const Icon(Icons.sms_outlined),
                      label: const Text('SMS'),
                    ),
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                      onPressed: () => _send(context, ref, r, 'email'),
                      icon: const Icon(Icons.email_outlined),
                      label: const Text('Email'),
                    ),
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                      onPressed: () => SharePlus.instance.share(ShareParams(text: r.text)),
                      icon: const Icon(Icons.share_outlined),
                      label: const Text('Share'),
                    ),
                  ],
                ),
                // ───── fix a mistake (owner only) ─────
                if (ref.watch(currentUserProvider)?.isOwner ?? false) ...[
                  SizedBox(height: context.gapMd),
                  if (!s.isOpening) ...[
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => EditSaleScreen(saleId: saleId))),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit this sale'),
                    ),
                    SizedBox(height: context.gapSm),
                  ],
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: Brand.danger),
                    onPressed: () => _cancelSale(context, ref, r),
                    icon: const Icon(Icons.delete_outline),
                    label: Text(s.isOpening ? 'Delete this balance' : 'Cancel sale and return stock'),
                  ),
                ],
                SizedBox(height: context.gapLg),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.add_shopping_cart),
                  label: const Text('New sale'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _row(BuildContext context, String k, String v, {Color? color, bool bold = false}) {
    final style = Theme.of(context)
        .textTheme
        .titleMedium
        ?.copyWith(color: color, fontWeight: bold ? FontWeight.w800 : FontWeight.w500);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [Text(k, style: style), Text(v, style: style)]),
    );
  }
}
