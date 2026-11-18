import 'package:flutter_test/flutter_test.dart';
import 'package:shop_tracker/core/constants.dart';
import 'package:shop_tracker/models/sync_queue_item.dart';
import 'package:shop_tracker/services/sync_service.dart';

/// In-memory queue that behaves like the real table.
class FakeStore implements SyncStore {
  FakeStore(this.items);
  List<SyncQueueItem> items;

  @override
  Future<List<SyncQueueItem>> pending({int limit = 100}) async => List.of(items);

  @override
  Future<void> markSuccess(SyncQueueItem item) async =>
      items = items.where((i) => i.id != item.id).toList();

  @override
  Future<void> markFailure(SyncQueueItem item, String error) async {
    items = [
      for (final i in items)
        if (i.id == item.id)
          SyncQueueItem(
              id: i.id,
              entityType: i.entityType,
              entityId: i.entityId,
              action: i.action,
              payloadJson: i.payloadJson,
              createdAt: i.createdAt,
              attempts: i.attempts + 1,
              lastError: error,
              lastAttemptAt: DateTime(2026, 1, 1, 12))
        else
          i
    ];
  }
}

class FakeApi implements AccountingApi {
  FakeApi(this.respond);
  final void Function(SyncQueueItem) respond;
  final sentIds = <int>[];

  @override
  Future<void> send(SyncQueueItem item) async {
    respond(item);
    sentIds.add(item.id!);
  }
}

SyncQueueItem item(int id, {int attempts = 0, DateTime? last}) => SyncQueueItem(
      id: id,
      entityType: 'sales',
      entityId: id,
      action: SyncAction.create,
      payloadJson: '{}',
      createdAt: DateTime(2026, 1, 1),
      attempts: attempts,
      lastAttemptAt: last,
    );

void main() {
  test('sends in order and removes accepted items', () async {
    final store = FakeStore([item(1), item(2), item(3)]);
    final api = FakeApi((_) {});
    final r = await SyncService(store: store, api: api).run();
    expect(api.sentIds, [1, 2, 3]);
    expect(r.sent, 3);
    expect(store.items, isEmpty);
  });

  test('offline: stops at the first failure and keeps every item', () async {
    final store = FakeStore([item(1), item(2), item(3)]);
    final api = FakeApi((i) {
      if (i.id == 2) throw const ApiException(null, 'No connection');
    });
    final r = await SyncService(store: store, api: api).run();
    expect(r.sent, 1);
    expect(r.error, isNotNull);
    expect(store.items.map((e) => e.id), [2, 3]); // nothing lost
    expect(store.items.first.attempts, 1);
    expect(store.items.first.lastError, contains('No connection'));
    expect(api.sentIds, [1]); // 3 was not attempted
  });

  test('a rejected record (4xx) does not block the others', () async {
    final store = FakeStore([item(1), item(2), item(3)]);
    final api = FakeApi((i) {
      if (i.id == 2) throw const ApiException(422, 'invalid');
    });
    final r = await SyncService(store: store, api: api).run();
    expect(r.sent, 2);
    expect(r.failed, 1);
    expect(r.error, isNull);
    expect(store.items.map((e) => e.id), [2]);
    expect(store.items.single.attempts, 1);
  });

  test('server errors (5xx, 429) mean retry later; 400/401/404 do not', () {
    expect(const ApiException(500, '').retryLater, isTrue);
    expect(const ApiException(503, '').retryLater, isTrue);
    expect(const ApiException(429, '').retryLater, isTrue);
    expect(const ApiException(null, '').retryLater, isTrue);
    expect(const ApiException(400, '').retryLater, isFalse);
    expect(const ApiException(401, '').retryLater, isFalse);
  });

  test('backoff grows 1,2,4,8 minutes and is capped at 6 hours', () {
    expect(SyncService.backoff(0), Duration.zero);
    expect(SyncService.backoff(1), const Duration(minutes: 1));
    expect(SyncService.backoff(2), const Duration(minutes: 2));
    expect(SyncService.backoff(4), const Duration(minutes: 8));
    expect(SyncService.backoff(30), const Duration(hours: 6));
  });

  test('items still backing off are skipped unless forced', () async {
    final last = DateTime(2026, 1, 1, 12, 0);
    final soon = last.add(const Duration(seconds: 30)); // backoff(1) = 1 min
    final store = FakeStore([item(1, attempts: 1, last: last), item(2)]);
    final api = FakeApi((_) {});
    final r = await SyncService(store: store, api: api).run(now: soon);
    expect(api.sentIds, [2]);
    expect(r.waiting, 1);

    final api2 = FakeApi((_) {});
    final r2 = await SyncService(store: store, api: api2).run(force: true, now: soon);
    expect(api2.sentIds, [1]);
    expect(r2.sent, 1);
    expect(store.items, isEmpty);
  });

  test('item becomes due once the backoff has passed', () {
    final last = DateTime(2026, 1, 1, 12);
    final it = item(1, attempts: 2, last: last); // wait 2 min
    expect(SyncService.isDue(it, last.add(const Duration(minutes: 1))), isFalse);
    expect(SyncService.isDue(it, last.add(const Duration(minutes: 2))), isTrue);
  });

  test('every entity type has an endpoint', () {
    for (final t in ['sales', 'payments', 'stock_movements', 'expenses', 'customers', 'products']) {
      expect(HttpAccountingApi.endpoints[t], isNotNull, reason: t);
    }
    expect(HttpAccountingApi.endpoints['stock_movements'], '/api/sync/stock');
  });
}
