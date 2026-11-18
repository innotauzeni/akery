import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;

import '../../core/spacing.dart';
import '../../providers/report_providers.dart';
import '../../services/report_formatter.dart';
import '../../services/report_service.dart';
import '../../widgets/common.dart';
import '../../widgets/customer_picker.dart';
import 'report_view_screen.dart';

/// Two tabs: create a report, or browse saved report files.
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Reports'),
            bottom: const TabBar(
              indicatorColor: Colors.white,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              tabs: [Tab(text: 'Create'), Tab(text: 'Saved files')],
            ),
          ),
          body: const TabBarView(children: [_CreateTab(), _SavedTab()]),
        ),
      );
}

class _CreateTab extends StatelessWidget {
  const _CreateTab();

  void _show(BuildContext context, Future<ReportData> Function(ReportService) build) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReportViewScreen(build: build)));

  Future<DateTime?> _pickDay(BuildContext context, String help) => showDatePicker(
        context: context,
        helpText: help,
        initialDate: DateTime.now(),
        firstDate: DateTime(2020),
        lastDate: DateTime.now().add(const Duration(days: 1)),
      );

  @override
  Widget build(BuildContext context) {
    final gap = SizedBox(height: context.gapSm);
    return ContentWidth(
      child: ListView(
        padding: context.pagePadding,
        children: [
          Text('Every report is shown here and saved as a text file you can share.',
              style: Theme.of(context).textTheme.bodySmall),
          SizedBox(height: context.gapMd),
          ActionCard(
            icon: Icons.today_outlined,
            title: 'Daily sales',
            subtitle: 'Every sale for a day, with profit',
            onTap: () async {
              final d = await _pickDay(context, 'Choose the day');
              if (d != null && context.mounted) _show(context, (s) => s.dailySales(d));
            },
          ),
          gap,
          ActionCard(
            icon: Icons.calendar_month_outlined,
            title: 'Monthly sales & profit',
            subtitle: 'Day-by-day totals for a month',
            onTap: () async {
              final d = await _pickDay(context, 'Pick any day in the month');
              if (d != null && context.mounted) _show(context, (s) => s.monthlySales(d));
            },
          ),
          gap,
          ActionCard(
            icon: Icons.inventory_2_outlined,
            title: 'Stock list',
            subtitle: 'All products, quantities and values',
            onTap: () => _show(context, (s) => s.stockList()),
          ),
          gap,
          ActionCard(
            icon: Icons.warning_amber_rounded,
            title: 'Low stock',
            subtitle: 'What to reorder',
            onTap: () => _show(context, (s) => s.lowStock()),
          ),
          gap,
          ActionCard(
            icon: Icons.account_balance_wallet_outlined,
            title: 'Credit / debtors list',
            subtitle: 'Who owes you and how much',
            onTap: () => _show(context, (s) => s.debtors()),
          ),
          gap,
          ActionCard(
            icon: Icons.person_outline,
            title: 'Customer statement',
            subtitle: 'Purchases and payments for one customer',
            onTap: () async {
              final c = await pickCustomer(context);
              if (c != null && context.mounted) _show(context, (s) => s.customerStatement(c));
            },
          ),
          gap,
          ActionCard(
            icon: Icons.receipt_long_outlined,
            title: 'Expenses',
            subtitle: 'Costs for a month',
            onTap: () async {
              final d = await _pickDay(context, 'Pick any day in the month');
              if (d != null && context.mounted) _show(context, (s) => s.expenses(d));
            },
          ),
        ],
      ),
    );
  }
}

class _SavedTab extends ConsumerWidget {
  const _SavedTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(savedReportsProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e')),
      data: (files) => files.isEmpty
          ? const EmptyState(
              icon: Icons.folder_open_outlined,
              title: 'No saved reports yet',
              message: 'Reports you open are saved here automatically.')
          : ContentWidth(
              child: ListView.separated(
                padding: context.pagePadding,
                itemCount: files.length,
                separatorBuilder: (_, _) => SizedBox(height: context.gapSm),
                itemBuilder: (_, i) => _FileTile(files[i]),
              ),
            ),
    );
  }
}

class _FileTile extends ConsumerWidget {
  const _FileTile(this.file);
  final File file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCsv = file.path.endsWith('.csv');
    final modified = file.lastModifiedSync();
    final kb = (file.lengthSync() / 1024).toStringAsFixed(1);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Icon(isCsv ? Icons.table_chart_outlined : Icons.description_outlined),
        title: Text(p.basename(file.path),
            maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
        subtitle: Text('${DateFormat('d MMM y, HH:mm').format(modified)} • $kb KB'),
        trailing: IconButton(
          tooltip: 'Delete',
          icon: const Icon(Icons.delete_outline),
          onPressed: () async {
            if (await confirmDeleteReport(context, file) == true) {
              await ref.read(reportFilesServiceProvider).delete(file);
              ref.read(reportsVersionProvider.notifier).state++;
            }
          },
        ),
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => SavedReportScreen(file: file))),
      ),
    );
  }
}
