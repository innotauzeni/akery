import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/spacing.dart';
import '../../core/theme.dart';
import '../../providers/sync_providers.dart';
import '../../widgets/common.dart';

/// What is waiting to be sent, and why anything failed. Nothing is ever lost:
/// items stay here until the accounting system accepts them.
class SyncStatusScreen extends ConsumerWidget {
  const SyncStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(queueItemsProvider);
    final running = ref.watch(syncControllerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Sync status')),
      bottomNavigationBar: SafeArea(
        child: Container(
          color: Colors.white,
          padding: EdgeInsets.all(context.gapMd),
          child: ContentWidth(
            child: FilledButton.icon(
              onPressed: running
                  ? null
                  : () async {
                      final r = await ref.read(syncControllerProvider.notifier).run(force: true);
                      if (r != null && context.mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(r.message)));
                      }
                    },
              icon: running
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.sync),
              label: Text(running ? 'Syncing…' : 'Sync now'),
            ),
          ),
        ),
      ),
      body: items.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) => list.isEmpty
            ? const EmptyState(
                icon: Icons.cloud_done_outlined,
                title: 'All synced',
                message: 'Nothing is waiting to be sent.')
            : ContentWidth(
                child: ListView.separated(
                  padding: context.pagePadding,
                  itemCount: list.length,
                  separatorBuilder: (_, _) => SizedBox(height: context.gapSm),
                  itemBuilder: (_, i) {
                    final it = list[i];
                    final failed = it.attempts > 0;
                    return Card(
                      child: ListTile(
                        leading: Icon(failed ? Icons.sync_problem : Icons.schedule,
                            color: failed ? Brand.warn : null),
                        title: Text('${it.entityType.replaceAll('_', ' ')} #${it.entityId} • ${it.action.name}',
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text([
                          'Saved ${DateFormat('d MMM, HH:mm').format(it.createdAt)}',
                          if (failed) 'Tried ${it.attempts}×',
                          if (it.lastError != null) it.lastError!,
                        ].join('\n')),
                        isThreeLine: failed,
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
