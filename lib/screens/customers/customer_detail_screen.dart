import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants.dart';
import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../models/sale.dart';
import '../../providers/customer_providers.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/repositories.dart';
import '../../widgets/common.dart';
import '../../widgets/payment_dialog.dart';
import '../../widgets/reminder_sheet.dart';
import '../sales/receipt_screen.dart';
import 'customer_form_screen.dart';

class CustomerDetailScreen extends ConsumerWidget {
  const CustomerDetailScreen({super.key, required this.customerId});
  final int customerId;

  Future<void> _receive(BuildContext context, WidgetRef ref, CustomerDetail d) async {
    final r = await askPayment(context,
        title: 'Payment from ${d.customer.name}', balance: d.owing);
    if (r == null) return;
    try {
      await ref.read(paymentRepoProvider).payCustomer(customerId, r.$1, r.$2);
      refreshInventory(ref);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Recorded ${Money.format(r.$1)} – applied to the oldest debts first')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(customerDetailProvider(customerId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Customer'),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () {
              final c = async.valueOrNull?.customer;
              if (c != null) {
                Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => CustomerFormScreen(customer: c)));
              }
            },
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (d) {
          if (d == null) {
            return const EmptyState(icon: Icons.person_off_outlined, title: 'Customer not found');
          }
          final c = d.customer;
          return ContentWidth(
            child: ListView(
              padding: context.pagePadding,
              children: [
                Card(
                  child: Padding(
                    padding: EdgeInsets.all(context.gapMd),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c.name,
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      SizedBox(height: context.gapSm),
                      if (c.phone != null) _info(Icons.phone_outlined, c.phone!),
                      if (c.effectiveWhatsapp != null && c.effectiveWhatsapp != c.phone)
                        _info(Icons.chat_outlined, c.effectiveWhatsapp!),
                      if (c.email != null) _info(Icons.email_outlined, c.email!),
                      if (c.notes != null) _info(Icons.notes_outlined, c.notes!),
                    ]),
                  ),
                ),
                SizedBox(height: context.gapMd),
                AdaptiveGrid(minTileWidth: 150, children: [
                  StatTile(
                      label: 'Owing now',
                      value: Money.format(d.owing),
                      icon: Icons.account_balance_wallet_outlined,
                      color: d.owing > 0 ? Brand.danger : Brand.ok),
                  StatTile(
                      label: 'Overdue',
                      value: Money.format(d.overdue),
                      icon: Icons.notification_important_outlined,
                      color: d.overdue > 0 ? Brand.danger : Brand.ok),
                  StatTile(
                      label: 'Total bought',
                      value: Money.format(d.totalBought),
                      icon: Icons.shopping_bag_outlined),
                ]),
                if (d.owing > 0) ...[
                  SizedBox(height: context.gapMd),
                  Row(children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _receive(context, ref, d),
                        icon: const Icon(Icons.payments_outlined),
                        label: const Text('Receive payment'),
                      ),
                    ),
                    SizedBox(width: context.gapMd),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => showReminderSheet(context, d.customer),
                        icon: const Icon(Icons.notifications_active_outlined),
                        label: const Text('Remind'),
                      ),
                    ),
                  ]),
                ],
                SizedBox(height: context.gapLg),
                _title(context, 'Purchases'),
                SizedBox(height: context.gapSm),
                if (d.sales.isEmpty)
                  const Padding(padding: EdgeInsets.all(8), child: Text('No purchases yet.'))
                else
                  for (final s in d.sales) ...[
                    _SaleCard(s, ref),
                    SizedBox(height: context.gapSm),
                  ],
                SizedBox(height: context.gapMd),
                _title(context, 'Payments received'),
                SizedBox(height: context.gapSm),
                if (d.payments.isEmpty)
                  const Padding(padding: EdgeInsets.all(8), child: Text('No payments yet.'))
                else
                  Card(
                    child: Column(children: [
                      for (var i = 0; i < d.payments.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.south_west, color: Brand.ok),
                          title: Text(Money.format(d.payments[i].amount),
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                              '${DateFormat('d MMM y, HH:mm').format(d.payments[i].date)}'
                              ' • ${d.payments[i].method} • Sale #${d.payments[i].saleId}'),
                        ),
                      ]
                    ]),
                  ),
                SizedBox(height: context.gapMd),
                _title(context, 'Reminders sent'),
                SizedBox(height: context.gapSm),
                _RemindersLog(customerId),
                SizedBox(height: context.gapLg),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _title(BuildContext context, String t) => Text(t,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold));

  Widget _info(IconData i, String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Icon(i, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(t)),
        ]),
      );
}

class _SaleCard extends StatelessWidget {
  const _SaleCard(this.s, this.ref);
  final Sale s;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (s.status) {
      SaleStatus.paid => ('Paid', Brand.ok),
      SaleStatus.owing => ('Owing', Brand.warn),
      SaleStatus.overdue => ('Overdue', Brand.danger),
    };
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => ReceiptScreen(saleId: s.id!))),
        child: Padding(
          padding: EdgeInsets.all(context.gapMd),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text('#${s.id} • ${DateFormat('d MMM y').format(s.date)}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              Chip(
                label: Text(label),
                labelStyle: TextStyle(color: color, fontWeight: FontWeight.w700),
                backgroundColor: color.withValues(alpha: 0.12),
                side: BorderSide.none,
                visualDensity: VisualDensity.compact,
              ),
            ]),
            Text('Total ${Money.format(s.totalAmount)} • Paid ${Money.format(s.amountPaid)}'),
            if (s.balanceDue > 0)
              Text(
                'Balance ${Money.format(s.balanceDue)}'
                '${s.dueDate == null ? '' : ' • due ${DateFormat('d MMM y').format(s.dueDate!)}'}',
                style: TextStyle(color: color, fontWeight: FontWeight.w700),
              ),
          ]),
        ),
      ),
    );
  }
}

class _RemindersLog extends ConsumerWidget {
  const _RemindersLog(this.customerId);
  final int customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(remindersProvider(customerId)).valueOrNull ?? const [];
    if (list.isEmpty) {
      return const Padding(padding: EdgeInsets.all(8), child: Text('No reminders sent yet.'));
    }
    return Card(
      child: Column(children: [
        for (var i = 0; i < list.length; i++) ...[
          if (i > 0) const Divider(height: 1),
          ListTile(
            dense: true,
            leading: Icon(switch (list[i].channel) {
              ReminderChannel.sms => Icons.sms_outlined,
              ReminderChannel.whatsapp => Icons.chat,
              ReminderChannel.email => Icons.email_outlined,
            }),
            title: Text(list[i].channel.name.toUpperCase()),
            subtitle: Text(
                '${DateFormat('d MMM y, HH:mm').format(list[i].sentAt)}\n${list[i].message}',
                maxLines: 3,
                overflow: TextOverflow.ellipsis),
            isThreeLine: true,
          ),
        ]
      ]),
    );
  }
}
