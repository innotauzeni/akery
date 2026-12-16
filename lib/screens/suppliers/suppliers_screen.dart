import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../providers/supplier_providers.dart';
import '../../widgets/common.dart';
import 'supplier_detail_screen.dart';
import 'supplier_form_screen.dart';

/// Who you buy from, and how much you still owe each of them.
class SuppliersScreen extends ConsumerWidget {
  const SuppliersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(suppliersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Suppliers')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SupplierFormScreen())),
        icon: const Icon(Icons.add),
        label: const Text('New supplier'),
      ),
      body: ContentWidth(
        child: data.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Could not load suppliers: $e')),
          data: (list) {
            if (list.isEmpty) {
              return EmptyState(
                icon: Icons.local_shipping_outlined,
                title: 'No suppliers yet',
                message: 'Add the people you buy stock from. When you buy on credit, the app keeps track of what '
                    'you still owe each one and reminds you who is due.',
                action: FilledButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SupplierFormScreen())),
                  icon: const Icon(Icons.add),
                  label: const Text('Add a supplier'),
                ),
              );
            }
            final owed = list.fold<int>(0, (a, s) => a + s.owing);
            final overdue = list.fold<int>(0, (a, s) => a + s.overdue);
            return ListView(
              padding: EdgeInsets.fromLTRB(context.gapMd, context.gapMd, context.gapMd, context.gapXl * 3),
              children: [
                Container(
                  padding: EdgeInsets.all(context.gapMd),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Brand.purple, Brand.deepPurple]),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('You owe suppliers', style: TextStyle(color: Colors.white70)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(Money.format(owed),
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                    ),
                    if (overdue > 0)
                      Text('${Money.format(overdue)} is overdue', style: const TextStyle(color: Brand.gold, fontWeight: FontWeight.w700)),
                  ]),
                ),
                SizedBox(height: context.gapMd),
                for (final s in list)
                  Card(
                    child: ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.local_shipping_outlined)),
                      title: Text(s.supplier.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(s.supplier.phone ?? 'No phone saved'),
                      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(s.owing > 0 ? Money.format(s.owing) : 'Paid up',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, color: s.owing > 0 ? Brand.danger : Brand.ok)),
                        if (s.overdue > 0) const Text('overdue', style: TextStyle(color: Brand.danger, fontSize: 12)),
                      ]),
                      onTap: () => Navigator.push(
                          context, MaterialPageRoute(builder: (_) => SupplierDetailScreen(supplierId: s.supplier.id!))),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
