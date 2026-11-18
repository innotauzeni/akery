import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../providers/report_providers.dart';
import '../../services/report_formatter.dart';
import '../../services/report_service.dart';

/// Scrollable monospaced text so columns stay aligned.
class _ReportText extends StatelessWidget {
  const _ReportText(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Card(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Padding(
            padding: EdgeInsets.all(context.gapMd),
            child: SelectableText(
              text,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 13 * context.scale,
                height: 1.35,
              ),
            ),
          ),
        ),
      );
}

/// Builds a report, shows it, and writes it to a .txt file straight away.
/// The CSV is written on request.
class ReportViewScreen extends ConsumerStatefulWidget {
  const ReportViewScreen({super.key, required this.build});
  final Future<ReportData> Function(ReportService) build;

  @override
  ConsumerState<ReportViewScreen> createState() => _ReportViewScreenState();
}

class _ReportViewScreenState extends ConsumerState<ReportViewScreen> {
  ReportData? _data;
  String? _text;
  File? _txt;
  String? _error;

  @override
  void initState() {
    super.initState();
    _generate();
  }

  Future<void> _generate() async {
    try {
      final data = await widget.build(ref.read(reportServiceProvider));
      final text = ReportFormatter.toText(data);
      final file = await ref
          .read(reportFilesServiceProvider)
          .write(data.fileName, text, ext: 'txt');
      ref.read(reportsVersionProvider.notifier).state++;
      if (!mounted) return;
      setState(() {
        _data = data;
        _text = text;
        _txt = file;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _saveCsv() async {
    final d = _data!;
    final f = await ref
        .read(reportFilesServiceProvider)
        .write(d.fileName, ReportFormatter.toCsv(d), ext: 'csv');
    ref.read(reportsVersionProvider.notifier).state++;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('CSV saved: ${p.basename(f.path)}'),
      action: SnackBarAction(
          label: 'Share',
          onPressed: () =>
              SharePlus.instance.share(ShareParams(files: [XFile(f.path)]))),
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(_data?.title ?? 'Report')),
        body: _error != null
            ? Center(child: Padding(padding: context.pagePadding, child: Text(_error!)))
            : _text == null
                ? const Center(child: CircularProgressIndicator())
                : ContentWidth(
                    maxWidth: 900,
                    child: ListView(
                      padding: context.pagePadding,
                      children: [
                        Row(children: [
                          const Icon(Icons.check_circle, color: Brand.ok, size: 18),
                          SizedBox(width: context.gapSm),
                          Expanded(
                            child: Text('Saved as ${p.basename(_txt!.path)}',
                                style: Theme.of(context).textTheme.bodySmall),
                          ),
                        ]),
                        SizedBox(height: context.gapSm),
                        Wrap(spacing: context.gapSm, runSpacing: context.gapSm, children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                            onPressed: () => SharePlus.instance
                                .share(ShareParams(files: [XFile(_txt!.path)])),
                            icon: const Icon(Icons.share_outlined),
                            label: const Text('Share'),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                            onPressed: _saveCsv,
                            icon: const Icon(Icons.table_chart_outlined),
                            label: const Text('Save as CSV'),
                          ),
                        ]),
                        SizedBox(height: context.gapMd),
                        _ReportText(_text!),
                      ],
                    ),
                  ),
      );
}

/// Opens a previously saved report file (txt or csv).
class SavedReportScreen extends ConsumerWidget {
  const SavedReportScreen({super.key, required this.file});
  final File file;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(
          title: Text(p.basename(file.path), style: const TextStyle(fontSize: 16)),
          actions: [
            IconButton(
              tooltip: 'Share',
              icon: const Icon(Icons.share_outlined),
              onPressed: () =>
                  SharePlus.instance.share(ShareParams(files: [XFile(file.path)])),
            ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final ok = await confirmDeleteReport(context, file);
                if (ok != true) return;
                await ref.read(reportFilesServiceProvider).delete(file);
                ref.read(reportsVersionProvider.notifier).state++;
                if (context.mounted) Navigator.pop(context);
              },
            ),
          ],
        ),
        body: FutureBuilder<String>(
          future: file.readAsString(),
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('${snap.error}'));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            return ContentWidth(
              maxWidth: 900,
              child: ListView(padding: context.pagePadding, children: [_ReportText(snap.data!)]),
            );
          },
        ),
      );
}

Future<bool?> confirmDeleteReport(BuildContext context, File f) => showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this report file?'),
        content: Text(p.basename(f.path)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete', style: TextStyle(color: Brand.danger))),
        ],
      ),
    );
