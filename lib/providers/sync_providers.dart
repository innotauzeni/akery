import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/sync_queue_item.dart';
import '../services/sync_runner.dart';
import '../services/sync_service.dart';
import 'inventory_providers.dart';
import 'repositories.dart';

/// Runs syncs from the UI. State = whether a sync is running right now.
class SyncController extends StateNotifier<bool> {
  SyncController(this._ref) : super(false);
  final Ref _ref;

  /// Safe to call often: ignored while a sync is already running.
  Future<SyncResult?> run({bool force = false}) async {
    if (state) return null;
    state = true;
    try {
      return await runSync(force: force);
    } catch (e) {
      return SyncResult(error: '$e');
    } finally {
      if (mounted) state = false;
      _ref.read(inventoryVersionProvider.notifier).state++; // refresh counts / last synced
    }
  }
}

final syncControllerProvider =
    StateNotifierProvider<SyncController, bool>((ref) => SyncController(ref));

final queueItemsProvider = FutureProvider.autoDispose<List<SyncQueueItem>>((ref) {
  ref.watch(inventoryVersionProvider);
  return ref.read(syncQueueRepoProvider).pending(limit: 500);
});
