import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants.dart';
import '../../core/currency.dart';
import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../providers/sales_providers.dart';
import '../../widgets/common.dart';
import 'receipt_screen.dart';

class SalesHistoryScreen extends ConsumerWidget {
  const SalesHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(salesHistoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Sales history')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) => list.isEmpty
            ? const EmptyState(icon: Icons.receipt_long_outlined, title: 'No sales yet')
            : ContentWidth(
                child: ListView.separated(
                  padding: context.pagePadding,
                  itemCount: list.length,
                  separatorBuilder: (_, _) => SizedBox(height: context.gapSm),
                  itemBuilder: (_, i) {
                    final s = list[i].sale;
                    final (label, color) = switch (s.status) {
                      SaleStatus.paid => ('Paid', Brand.ok),
                      SaleStatus.owing => ('Owing', Brand.warn),
                      SaleStatus.overdue => ('Overdue', Brand.danger),
                    };
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => ReceiptScreen(saleId: s.id!))),
                        title: Text('#${s.id} • ${Money.format(s.totalAmount)}',
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text([
                          DateFormat('d MMM, HH:mm').format(s.date),
                          list[i].customerName ?? 'Walk-in',
                          if (s.isOpening) 'Opening balance',
                        ].join(' • ')),
                        trailing: Chip(
                          label: Text(label),
                          labelStyle: TextStyle(color: color, fontWeight: FontWeight.w700),
                          backgroundColor: color.withValues(alpha: 0.12),
                          side: BorderSide.none,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
