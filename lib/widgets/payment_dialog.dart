import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/currency.dart';
import '../core/spacing.dart';
import 'inputs.dart';

/// Asks how much was paid and how. Returns (amountInCents, method) or null.
/// [balance] is the maximum that can be paid.
Future<(int, String)?> askPayment(
  BuildContext context, {
  required String title,
  required int balance,
}) async {
  final amount = TextEditingController(text: centsToText(balance));
  final form = GlobalKey<FormState>();
  var method = paymentMethods.first;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: Text(title),
        content: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Balance owing: ${Money.format(balance)}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              SizedBox(height: ctx.gapMd),
              TextFormField(
                controller: amount,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Amount received',
                  prefixText: '${Money.symbol} ',
                  suffixIcon: TextButton(
                    onPressed: () => amount.text = centsToText(balance),
                    child: const Text('Full'),
                  ),
                ),
                validator: (v) {
                  final c = Money.parse(v ?? '');
                  if (c == null || c <= 0) return 'Enter an amount';
                  if (c > balance) return 'More than the balance';
                  return null;
                },
              ),
              SizedBox(height: ctx.gapMd),
              Wrap(spacing: ctx.gapSm, children: [
                for (final m in paymentMethods)
                  ChoiceChip(
                      label: Text(m[0].toUpperCase() + m.substring(1)),
                      selected: method == m,
                      onSelected: (_) => setS(() => method = m)),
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
              child: const Text('Save payment')),
        ],
      ),
    ),
  );
  final cents = Money.parse(amount.text);
  disposeAfterRoute([amount]);
  if (ok != true || cents == null) return null;
  return (cents, method);
}
