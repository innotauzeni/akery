import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../data/customer_repository.dart';
import '../../providers/customer_providers.dart';
import '../../widgets/common.dart';
import 'customer_detail_screen.dart';
import 'customer_form_screen.dart';

/// Customers and who owes what (credit).
class CustomersScreen extends ConsumerWidget {
  const CustomersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(filteredBalancesProvider);
    final summary = ref.watch(creditSummaryProvider);
    final filter = ref.watch(customerFilterProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Customers')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const CustomerFormScreen())),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add customer'),
      ),
      body: ContentWidth(
        child: Column(children: [
          Padding(
            padding: EdgeInsets.fromLTRB(context.gapMd, context.gapMd, context.gapMd, 0),
            child: summary.maybeWhen(
              data: (s) => AdaptiveGrid(minTileWidth: 150, children: [
                StatTile(
                    label: 'Owed to you (${s.customersOwing} customers)',
                    value: Money.format(s.totalOwing),
                    icon: Icons.account_balance_wallet_outlined,
                    color: Brand.warn),
                StatTile(
                    label: 'Overdue (${s.overdueCustomers} customers)',
                    value: Money.format(s.overdueAmount),
                    icon: Icons.notification_important_outlined,
                    color: Brand.danger),
              ]),
              orElse: () => const SizedBox.shrink(),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(context.gapMd),
            child: TextField(
              decoration: const InputDecoration(
                  hintText: 'Search name or phone…', prefixIcon: Icon(Icons.search)),
              onChanged: (v) => ref.read(customerSearchProvider.notifier).state = v,
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: context.gapMd),
            child: Row(children: [
              for (final f in CustomerFilter.values) ...[
                ChoiceChip(
                  label: Text(switch (f) {
                    CustomerFilter.all => 'All',
                    CustomerFilter.owing => 'Owing',
                    CustomerFilter.overdue => 'Overdue',
                  }),
                  selected: filter == f,
                  onSelected: (_) => ref.read(customerFilterProvider.notifier).state = f,
                ),
                SizedBox(width: context.gapSm),
              ],
            ]),
          ),
          Expanded(
            child: list.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('$e')),
              data: (items) => items.isEmpty
                  ? EmptyState(
                      icon: Icons.people_outline,
                      title: filter == CustomerFilter.all
                          ? 'No customers yet'
                          : 'Nobody here 🎉',
                      message: filter == CustomerFilter.all
                          ? 'Add a customer, or add one while making a credit sale.'
                          : null)
                  : ListView.separated(
                      padding: EdgeInsets.fromLTRB(
                          context.gapMd, context.gapMd, context.gapMd, context.gapXl * 3),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => SizedBox(height: context.gapSm),
                      itemBuilder: (_, i) => _CustomerTile(items[i]),
                    ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _CustomerTile extends StatelessWidget {
  const _CustomerTile(this.b);
  final CustomerBalance b;

  @override
  Widget build(BuildContext context) {
    final c = b.customer;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => CustomerDetailScreen(customerId: c.id!))),
        contentPadding:
            EdgeInsets.symmetric(horizontal: context.gapMd, vertical: context.gapXs),
        leading: CircleAvatar(
          backgroundColor: Brand.purple.withValues(alpha: 0.12),
          child: Text(c.name.isEmpty ? '?' : c.name[0].toUpperCase(),
              style: const TextStyle(color: Brand.purple, fontWeight: FontWeight.bold)),
        ),
        title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(c.phone ?? 'No phone'),
        trailing: b.totalOwing > 0
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(Money.format(b.totalOwing),
                      style: const TextStyle(
                          color: Brand.danger, fontWeight: FontWeight.w800)),
                  Text(b.overdue > 0 ? 'Overdue' : 'Owing',
                      style: TextStyle(
                          fontSize: 12,
                          color: b.overdue > 0 ? Brand.danger : Brand.warn,
                          fontWeight: FontWeight.w600)),
                ],
              )
            : const Text('Settled',
                style: TextStyle(color: Brand.ok, fontWeight: FontWeight.w600)),
      ),
    );
  }
}
