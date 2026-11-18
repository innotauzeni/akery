import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../providers/inventory_providers.dart';
import '../../services/csv_export_service.dart';
import '../../services/csv_import_service.dart';
import 'restore_flow.dart';

final lastBackupProvider = FutureProvider.autoDispose<DateTime?>((ref) {
  ref.watch(inventoryVersionProvider);
  return ref.read(backupServiceProvider).lastBackup();
});

/// Back up everything, restore it, or move data in and out with CSV files.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _run(Future<void> Function() job) async {
    setState(() => _busy = true);
    try {
      await job();
    } catch (e) {
      if (mounted) _msg('Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---- full backup ----

  Future<void> _backupNow() => _run(() async {
        final f = await ref.read(backupServiceProvider).exportBackup();
        refreshInventory(ref);
        await SharePlus.instance
            .share(ShareParams(files: [XFile(f.path)], text: 'Akery Shop backup'));
      });

  // ---- CSV ----

  Future<void> _exportCsv() => _run(() async {
        final files = await CsvExportService().exportAll();
        refreshInventory(ref);
        await SharePlus.instance.share(ShareParams(
          files: [for (final f in files) XFile(f.path)],
          text: 'Akery Shop data (CSV)',
        ));
      });

  Future<void> _shareTemplates() => _run(() async {
        final dir = Directory(
            p.join((await getApplicationDocumentsDirectory()).path, 'exports', 'templates'));
        await dir.create(recursive: true);
        final a = await File(p.join(dir.path, 'products_template.csv'))
            .writeAsString('﻿${CsvTemplates.products()}');
        final b = await File(p.join(dir.path, 'customers_template.csv'))
            .writeAsString('﻿${CsvTemplates.customers()}');
        await SharePlus.instance
            .share(ShareParams(files: [XFile(a.path), XFile(b.path)], text: 'Akery Shop import templates'));
      });

  Future<String?> _readCsv() async {
    final picked = await FilePicker.pickFile(dialogTitle: 'Choose a CSV file');
    final path = picked?.path;
    if (path == null) return null;
    final bytes = await File(path).readAsBytes();
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return latin1.decode(bytes); // Excel "CSV" saved with a Windows code page
    }
  }

  Future<void> _import({required bool products}) async {
    final text = await _readCsv();
    if (text == null || !mounted) return;
    final rows = CsvImportService.rowCount(text);
    if (rows == 0) {
      _msg('That file has no data rows. Use the template.');
      return;
    }
    final label = products ? 'products' : 'customers';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Import $rows $label?'),
        content: Text(products
            ? 'New products are added with the quantity as opening stock. Products that '
                'already exist (same name and size, or same barcode) only get their prices '
                'updated – their stock is not changed.'
            : 'New customers are added, and any amount owing becomes a balance brought '
                'forward. Customers that already exist only get their contact details updated.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Import')),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    await _run(() async {
      final svc = CsvImportService();
      final res = products ? await svc.importProducts(text) : await svc.importCustomers(text);
      refreshInventory(ref);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Import finished'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(res.summary, style: const TextStyle(fontWeight: FontWeight.w700)),
              if (res.errors.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text('Some rows were skipped:'),
                const SizedBox(height: 4),
                for (final e in res.errors) Text('• $e', style: const TextStyle(fontSize: 13)),
              ],
            ]),
          ),
          actions: [
            FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK')),
          ],
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final last = ref.watch(lastBackupProvider).valueOrNull;
    final small = Theme.of(context).textTheme.bodySmall;
    Widget title(String t, String sub) => Padding(
          padding: EdgeInsets.only(top: context.gapLg, bottom: context.gapSm),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            Text(sub, style: small),
          ]),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Backup & data')),
      body: ContentWidth(
        child: ListView(
          padding: context.pagePadding,
          children: [
            Card(
              child: ListTile(
                leading: Icon(last == null ? Icons.warning_amber_rounded : Icons.verified_outlined,
                    color: last == null ? Brand.warn : Brand.ok),
                title: Text(last == null
                    ? 'No backup yet'
                    : 'Last backup: ${DateFormat('d MMM y, HH:mm').format(last)}'),
                subtitle: const Text('Back up often. If the phone is lost, broken or reset, '
                    'a backup brings your business back.'),
              ),
            ),
            title('Full backup (recommended)', 'One file with everything: stock, sales, customers, payments, users.'),
            FilledButton.icon(
              onPressed: _busy ? null : _backupNow,
              icon: const Icon(Icons.upload_file_outlined),
              label: const Text('Back up now'),
            ),
            SizedBox(height: context.gapXs),
            Text('Send the file to yourself on WhatsApp or email, or save it to Google Drive.', style: small),
            SizedBox(height: context.gapMd),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _run(() async {
                    await runRestoreFlow(context, ref);
                  }),
              icon: const Icon(Icons.restore),
              label: const Text('Restore from a backup file'),
            ),
            title('Spreadsheet (CSV)',
                'Open in Excel or Google Sheets, or bring your existing lists into the app.'),
            OutlinedButton.icon(
              onPressed: _busy ? null : _exportCsv,
              icon: const Icon(Icons.table_chart_outlined),
              label: const Text('Export all data to CSV'),
            ),
            SizedBox(height: context.gapSm),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _import(products: true),
              icon: const Icon(Icons.inventory_2_outlined),
              label: const Text('Import products (CSV)'),
            ),
            SizedBox(height: context.gapSm),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _import(products: false),
              icon: const Icon(Icons.people_outline),
              label: const Text('Import customers & balances (CSV)'),
            ),
            SizedBox(height: context.gapSm),
            TextButton.icon(
              onPressed: _busy ? null : _shareTemplates,
              icon: const Icon(Icons.download_outlined),
              label: const Text('Get blank CSV templates'),
            ),
            SizedBox(height: context.gapSm),
            Text(
              'CSV brings back your stock, prices, customers and who owes what. It does not '
              'bring back sales history – only the full backup does that.',
              style: small,
            ),
            SizedBox(height: context.gapMd),
            Text(
              'The accounting API key and PIN are kept in secure storage and are not in backups – '
              'enter them again on a new phone.',
              style: small,
            ),
            if (_busy) ...[
              SizedBox(height: context.gapLg),
              const Center(child: CircularProgressIndicator()),
            ],
            SizedBox(height: context.gapLg),
          ],
        ),
      ),
    );
  }
}
