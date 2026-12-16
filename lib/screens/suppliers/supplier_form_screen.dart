import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/spacing.dart';
import '../../data/supplier_repository.dart';
import '../../models/supplier.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/supplier_providers.dart';

/// Add or edit a supplier. Returns the supplier id when saved.
class SupplierFormScreen extends ConsumerStatefulWidget {
  const SupplierFormScreen({super.key, this.supplier});
  final Supplier? supplier;

  @override
  ConsumerState<SupplierFormScreen> createState() => _SupplierFormScreenState();
}

class _SupplierFormScreenState extends ConsumerState<SupplierFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.supplier?.name ?? '');
  late final _phone = TextEditingController(text: widget.supplier?.phone ?? '');
  late final _notes = TextEditingController(text: widget.supplier?.notes ?? '');
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final repo = ref.read(supplierRepoProvider);
    final s = Supplier(
      id: widget.supplier?.id,
      name: _name.text.trim(),
      phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      createdAt: widget.supplier?.createdAt ?? DateTime.now(),
    );
    try {
      int id;
      if (s.id == null) {
        id = await repo.insert(s);
      } else {
        await repo.update(s);
        id = s.id!;
      }
      refreshInventory(ref);
      if (mounted) Navigator.pop(context, id);
    } on SupplierException catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final gap = SizedBox(height: context.gapMd);
    return Scaffold(
      appBar: AppBar(title: Text(widget.supplier == null ? 'New supplier' : 'Edit supplier')),
      body: ContentWidth(
        child: Form(
          key: _form,
          child: ListView(padding: context.pagePadding, children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Supplier name', prefixIcon: Icon(Icons.local_shipping_outlined)),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            gap,
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone (optional)', prefixIcon: Icon(Icons.phone_outlined)),
            ),
            gap,
            TextFormField(
              controller: _notes,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Notes (optional)', prefixIcon: Icon(Icons.notes_outlined)),
            ),
            SizedBox(height: context.gapLg),
            FilledButton(onPressed: _saving ? null : _save, child: const Text('Save supplier')),
          ]),
        ),
      ),
    );
  }
}
