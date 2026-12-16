import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/inventory_providers.dart';
import '../providers/supplier_providers.dart';
import '../screens/suppliers/supplier_form_screen.dart';

/// "Who did you buy this from?" with a quick way to add a new supplier.
class SupplierPicker extends ConsumerWidget {
  const SupplierPicker({super.key, required this.value, required this.onChanged});
  final int? value;
  final ValueChanged<int?> onChanged;

  static const _addNew = -1;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(suppliersProvider).valueOrNull ?? const [];
    final known = list.any((s) => s.supplier.id == value);
    return DropdownButtonFormField<int?>(
      key: ValueKey('${list.length}-$value'),
      initialValue: known ? value : null,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Supplier (optional)', prefixIcon: Icon(Icons.local_shipping_outlined)),
      items: [
        const DropdownMenuItem<int?>(value: null, child: Text('No supplier')),
        for (final s in list) DropdownMenuItem<int?>(value: s.supplier.id, child: Text(s.supplier.name)),
        const DropdownMenuItem<int?>(value: _addNew, child: Text('+ New supplier')),
      ],
      onChanged: (v) async {
        if (v == _addNew) {
          final id = await Navigator.push<int>(context, MaterialPageRoute(builder: (_) => const SupplierFormScreen()));
          if (id != null) {
            refreshInventory(ref);
            onChanged(id);
          }
          return;
        }
        onChanged(v);
      },
    );
  }
}
