import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/spacing.dart';
import '../models/customer.dart';
import 'inputs.dart';
import '../providers/repositories.dart';
import 'common.dart';

/// Bottom sheet to choose a customer, or add a new one on the spot.
Future<Customer?> pickCustomer(BuildContext context) => showModalBottomSheet<Customer>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _CustomerSheet(),
    );

class _CustomerSheet extends ConsumerStatefulWidget {
  const _CustomerSheet();

  @override
  ConsumerState<_CustomerSheet> createState() => _CustomerSheetState();
}

class _CustomerSheetState extends ConsumerState<_CustomerSheet> {
  String _q = '';
  final int _reload = 0;

  Future<void> _add() async {
    final created = await showNewCustomerDialog(context, ref);
    if (created != null && mounted) Navigator.pop(context, created);
  }

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
        heightFactor: 0.85,
        child: Padding(
          padding: EdgeInsets.fromLTRB(context.gapMd, 0, context.gapMd, context.gapMd),
          child: Column(children: [
            TextField(
              decoration: const InputDecoration(
                  hintText: 'Search customer…', prefixIcon: Icon(Icons.search)),
              onChanged: (v) => setState(() => _q = v),
            ),
            SizedBox(height: context.gapSm),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('New customer'),
                onPressed: _add,
              ),
            ),
            Expanded(
              child: FutureBuilder<List<Customer>>(
                key: ValueKey('$_q$_reload'),
                future: ref.read(customerRepoProvider).getAll(search: _q),
                builder: (context, snap) {
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  final list = snap.data!;
                  if (list.isEmpty) {
                    return const EmptyState(
                        icon: Icons.person_search, title: 'No customer found');
                  }
                  return ListView.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) => ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                      title: Text(list[i].name),
                      subtitle: Text(list[i].phone ?? 'No phone'),
                      onTap: () => Navigator.pop(context, list[i]),
                    ),
                  );
                },
              ),
            ),
          ]),
        ),
      );
}

/// Quick "add customer" dialog (full customer screens come in phase 4).
Future<Customer?> showNewCustomerDialog(BuildContext context, WidgetRef ref) async {
  final name = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  final form = GlobalKey<FormState>();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('New customer'),
      content: Form(
        key: form,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            SizedBox(height: ctx.gapMd),
            TextFormField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                  labelText: 'Phone (with country code)', hintText: '+263 77 123 4567'),
            ),
            SizedBox(height: ctx.gapMd),
            TextFormField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email (optional)'),
            ),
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
  );
  Customer? result;
  if (ok == true) {
    final repo = ref.read(customerRepoProvider);
    final c = Customer(
      name: name.text.trim(),
      phone: phone.text.trim().isEmpty ? null : phone.text.trim(),
      email: email.text.trim().isEmpty ? null : email.text.trim(),
      createdAt: DateTime.now(),
    );
    final id = await repo.insert(c);
    result = await repo.getById(id);
  }
  disposeAfterRoute([name, phone, email]);
  return result;
}
