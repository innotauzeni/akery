import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../models/expense.dart';
import '../../providers/dashboard_providers.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/repositories.dart';
import '../../widgets/common.dart';
import '../../widgets/inputs.dart';

const _expenseCategories = ['Transport', 'Rent', 'Airtime', 'Supplies', 'Other'];

/// Business expenses (taken off profit). This month's list + add / delete.
class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final desc = TextEditingController();
    final amount = TextEditingController();
    final form = GlobalKey<FormState>();
    var category = _expenseCategories.first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Add expense'),
          content: Form(
            key: form,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(
                  controller: desc,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'What was it for?'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                SizedBox(height: ctx.gapMd),
                MoneyField(controller: amount, label: 'Amount'),
                SizedBox(height: ctx.gapMd),
                Wrap(spacing: ctx.gapSm, children: [
                  for (final c in _expenseCategories)
                    ChoiceChip(
                        label: Text(c),
                        selected: category == c,
                        onSelected: (_) => setS(() => category = c)),
                ]),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
                onPressed: () {
                  if (form.currentState!.validate()) Navigator.pop(ctx, true);
                },
                child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok == true) {
      await ref.read(expenseRepoProvider).insert(Expense(
            description: desc.text.trim(),
            amount: Money.parse(amount.text) ?? 0,
            date: DateTime.now(),
            category: category,
          ));
      refreshInventory(ref);
    }
    disposeAfterRoute([desc, amount]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(monthExpensesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Expenses')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add expense'),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) {
          final total = list.fold<int>(0, (s, e) => s + e.amount);
          return ContentWidth(
            child: list.isEmpty
                ? const EmptyState(
                    icon: Icons.receipt_outlined,
                    title: 'No expenses this month',
                    message: 'Add rent, transport, airtime and other costs so your '
                        'profit is correct.')
                : ListView(
                    padding: EdgeInsets.fromLTRB(
                        context.gapMd, context.gapMd, context.gapMd, context.gapXl * 3),
                    children: [
                      StatTile(
                          label: 'Total this month',
                          value: Money.format(total),
                          icon: Icons.receipt_long_outlined,
                          color: Brand.danger),
                      SizedBox(height: context.gapMd),
                      for (final e in list) ...[
                        Card(
                          child: ListTile(
                            title: Text(e.description,
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(
                                '${e.category ?? ''} • ${DateFormat('d MMM, HH:mm').format(e.date)}'),
                            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                              Text(Money.format(e.amount),
                                  style: const TextStyle(fontWeight: FontWeight.w800)),
                              IconButton(
                                tooltip: 'Delete',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () async {
                                  await ref.read(expenseRepoProvider).delete(e.id!);
                                  refreshInventory(ref);
                                },
                              ),
                            ]),
                          ),
                        ),
                        SizedBox(height: context.gapSm),
                      ],
                    ],
                  ),
          );
        },
      ),
    );
  }
}
