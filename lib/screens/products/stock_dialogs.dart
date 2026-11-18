import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../models/product.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/repositories.dart';
import '../../widgets/inputs.dart';

/// Quick restock of ONE product (for many products use Stock entry).
Future<void> showRestockDialog(BuildContext context, WidgetRef ref, Product p) async {
  final qty = TextEditingController();
  final cost = TextEditingController(text: centsToText(p.costPrice));
  final form = GlobalKey<FormState>();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Restock ${p.name}'),
      content: Form(
        key: form,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            IntField(controller: qty, label: 'Quantity received', min: 1),
            SizedBox(height: ctx.gapMd),
            MoneyField(controller: cost, label: 'Cost price per item'),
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
            child: const Text('Add stock')),
      ],
    ),
  );
  if (ok == true) {
    await ref
        .read(productRepoProvider)
        .restock(p.id!, int.parse(qty.text), Money.parse(cost.text) ?? p.costPrice);
    refreshInventory(ref);
  }
  disposeAfterRoute([qty, cost]);
}

/// Remove stock with a reason (damaged, gift, lost, ...).
Future<void> showAdjustDialog(BuildContext context, WidgetRef ref, Product p) async {
  final qty = TextEditingController();
  final other = TextEditingController();
  final form = GlobalKey<FormState>();
  var reason = 'Damaged';
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: Text('Remove stock: ${p.name}'),
        content: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              IntField(
                  controller: qty,
                  label: 'How many to remove?',
                  helper: 'Currently ${p.quantityInStock} in stock',
                  min: 1),
              SizedBox(height: ctx.gapMd),
              Wrap(
                spacing: ctx.gapSm,
                children: [
                  for (final r in ['Damaged', 'Gift', 'Lost', 'Other'])
                    ChoiceChip(
                        label: Text(r),
                        selected: reason == r,
                        onSelected: (_) => setS(() => reason = r)),
                ],
              ),
              if (reason == 'Other') ...[
                SizedBox(height: ctx.gapMd),
                TextFormField(
                  controller: other,
                  decoration: const InputDecoration(labelText: 'Reason'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
              ],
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
              child: const Text('Remove')),
        ],
      ),
    ),
  );
  if (ok == true) {
    await ref.read(productRepoProvider).adjust(
        p.id!, int.parse(qty.text), reason == 'Other' ? other.text.trim() : reason);
    refreshInventory(ref);
  }
  disposeAfterRoute([qty, other]);
}
