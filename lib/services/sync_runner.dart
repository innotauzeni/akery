import '../data/settings_repository.dart';
import '../data/sync_queue_repository.dart';
import '../models/app_settings.dart';
import 'api_key_store.dart';
import 'sync_service.dart';

/// Builds a [SyncService] from the saved settings and runs it.
/// Used by the app (button, connectivity, start-up) and by the background job.
Future<SyncResult> runSync({bool force = false}) async {
  final repo = SettingsRepository();
  final settings = AppSettings.fromMap(await repo.all());
  if (settings.apiUrl.isEmpty) return const SyncResult(notConfigured: true);

  final api = HttpAccountingApi(
    baseUrl: settings.apiUrl,
    apiKey: await ApiKeyStore().read(),
  );
  final result = await SyncService(store: SyncQueueRepository(), api: api).run(force: force);
  if (result.sent > 0) {
    await repo.set(SK.lastSynced, DateTime.now().toIso8601String());
  }
  return result;
}
