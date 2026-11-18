import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../models/customer.dart';
import '../../providers/inventory_providers.dart';
import '../../providers/repositories.dart';

class CustomerFormScreen extends ConsumerStatefulWidget {
  const CustomerFormScreen({super.key, this.customer});
  final Customer? customer;

  @override
  ConsumerState<CustomerFormScreen> createState() => _CustomerFormScreenState();
}

class _CustomerFormScreenState extends ConsumerState<CustomerFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.customer?.name);
  late final _phone = TextEditingController(text: widget.customer?.phone);
  late final _whatsapp = TextEditingController(text: widget.customer?.whatsappNumber);
  late final _email = TextEditingController(text: widget.customer?.email);
  late final _notes = TextEditingController(text: widget.customer?.notes);
  bool _saving = false;

  bool get _editing => widget.customer != null;

  @override
  void dispose() {
    for (final c in [_name, _phone, _whatsapp, _email, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _n(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final repo = ref.read(customerRepoProvider);
    final c = Customer(
      id: widget.customer?.id,
      name: _name.text.trim(),
      phone: _n(_phone),
      whatsappNumber: _n(_whatsapp) ?? _n(_phone), // defaults to phone
      email: _n(_email),
      notes: _n(_notes),
      createdAt: widget.customer?.createdAt ?? DateTime.now(),
    );
    if (_editing) {
      await repo.update(c);
    } else {
      await repo.insert(c);
    }
    refreshInventory(ref);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete customer?'),
        content: Text('Delete ${widget.customer!.name}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete', style: TextStyle(color: Brand.danger))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(customerRepoProvider).delete(widget.customer!.id!);
      refreshInventory(ref);
      if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('This customer has sales on record, so they cannot be deleted.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final gap = SizedBox(height: context.gapMd);
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Edit customer' : 'New customer'),
        actions: [
          if (_editing)
            IconButton(onPressed: _delete, icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: ContentWidth(
        child: Form(
          key: _form,
          child: ListView(
            padding: context.pagePadding,
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              gap,
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                    labelText: 'Phone (with country code)', hintText: '+263 77 123 4567'),
              ),
              gap,
              TextFormField(
                controller: _whatsapp,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                    labelText: 'WhatsApp number',
                    helperText: 'Leave empty to use the phone number'),
              ),
              gap,
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email (optional)'),
              ),
              gap,
              TextFormField(
                controller: _notes,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Notes (optional)'),
              ),
              SizedBox(height: context.gapLg),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check),
                label: Text(_editing ? 'Save changes' : 'Save customer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
