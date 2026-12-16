import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants.dart';
import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../data/supplier_repository.dart';
import '../../models/supplier.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/settings_providers.dart';
import '../../providers/supplier_providers.dart';
import '../../widgets/inputs.dart';

/// Record something bought from a supplier without receiving stock (rent, transport, goods that are not tracked...).
/// For goods that go into stock, use Stock entry and pick the supplier there.
class SupplierBillFormScreen extends ConsumerStatefulWidget {
  const SupplierBillFormScreen({super.key, required this.supplier});
  final Supplier supplier;

  @override
  ConsumerState<SupplierBillFormScreen> createState() => _SupplierBillFormScreenState();
}

class _SupplierBillFormScreenState extends ConsumerState<SupplierBillFormScreen> {
  final _form = GlobalKey<FormState>();
  final _total = TextEditingController();
  final _paid = TextEditingController(text: '0');
  final _note = TextEditingController();
  DateTime? _due;
  String _method = paymentMethods.first;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_total, _paid, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDue(int defaultDays) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _due ?? now.add(Duration(days: defaultDays)),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 730)),
    );
    if (d != null) setState(() => _due = d);
  }

  Future<void> _save(int defaultDays) async {
    if (!_form.currentState!.validate()) return;
    final total = Money.parse(_total.text) ?? 0;
    final paid = Money.parse(_paid.text) ?? 0;
    setState(() => _saving = true);
    try {
      await ref.read(supplierRepoProvider).addBill(
            SupplierBill(
              supplierId: widget.supplier.id!,
              date: DateTime.now(),
              total: total,
              paid: paid,
              dueDate: paid < total ? (_due ?? DateTime.now().add(Duration(days: defaultDays))) : null,
              note: _note.text.trim().isEmpty ? null : _note.text.trim(),
            ),
            method: _method,
          );
      refreshInventory(ref);
      if (mounted) Navigator.pop(context, true);
    } on SupplierException catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final days = ref.watch(appSettingsProvider).valueOrNull?.creditDays ?? defaultCreditDays;
    final gap = SizedBox(height: context.gapMd);
    final total = Money.parse(_total.text) ?? 0;
    final paid = Money.parse(_paid.text) ?? 0;
    return Scaffold(
      appBar: AppBar(title: Text('Purchase from ${widget.supplier.name}')),
      body: ContentWidth(
        child: Form(
          key: _form,
          child: ListView(padding: context.pagePadding, children: [
            MoneyField(controller: _total, label: 'Total you were charged', onChanged: (_) => setState(() {})),
            gap,
            MoneyField(controller: _paid, label: 'Paid so far', onChanged: (_) => setState(() {}), required: false),
            if (paid > total && total > 0)
              Padding(
                padding: EdgeInsets.only(top: context.gapXs),
                child: Text('Paid is more than the total.', style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            if (total > paid) ...[
              SizedBox(height: context.gapXs),
              Text('You still owe ${Money.format(total - paid)}', style: const TextStyle(fontWeight: FontWeight.w800)),
              gap,
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_outlined),
                title: Text('Pay by ${DateFormat('d MMM y').format(_due ?? DateTime.now().add(Duration(days: days)))}'),
                subtitle: const Text('Tap to change the date'),
                onTap: () => _pickDue(days),
              ),
            ],
            gap,
            if (paid > 0)
              Wrap(spacing: context.gapSm, children: [
                for (final m in paymentMethods)
                  ChoiceChip(label: Text(m), selected: _method == m, onSelected: (_) => setState(() => _method = m)),
              ]),
            if (paid > 0) gap,
            TextFormField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'What was it for? (optional)', prefixIcon: Icon(Icons.notes_outlined)),
            ),
            SizedBox(height: context.gapLg),
            FilledButton(onPressed: _saving ? null : () => _save(days), child: const Text('Save purchase')),
          ]),
        ),
      ),
    );
  }
}
