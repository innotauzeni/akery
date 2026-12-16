import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/sync_queue_item.dart';

/// Where queued changes are read from / acknowledged (the sync_queue table).
abstract class SyncStore {
  Future<List<SyncQueueItem>> pending({int limit});
  Future<void> markSuccess(SyncQueueItem item);
  Future<void> markFailure(SyncQueueItem item, String error);
}

/// A failed call. [statusCode] is null for network problems (offline, timeout).
class ApiException implements Exception {
  final int? statusCode;
  final String message;
  const ApiException(this.statusCode, this.message);

  /// Server/network trouble: stop and try again later.
  /// Other 4xx = this one record was rejected; carry on with the rest.
  bool get retryLater =>
      statusCode == null || statusCode! >= 500 || statusCode == 408 || statusCode == 429;

  @override
  String toString() => statusCode == null ? message : 'HTTP $statusCode: $message';
}

/// The accounting system. Swap the implementation to change the endpoint format.
abstract class AccountingApi {
  /// Sends ONE queue item. Must throw [ApiException] on any failure.
  Future<void> send(SyncQueueItem item);
}

/// Default JSON-over-HTTP implementation.
///   POST {baseUrl}/api/sync/{sales|payments|stock|expenses|customers|products}
class HttpAccountingApi implements AccountingApi {
  HttpAccountingApi({required String baseUrl, required this.apiKey, http.Client? client})
      : baseUrl = baseUrl.trim().replaceAll(RegExp(r'/+$'), ''),
        _client = client ?? http.Client();

  final String baseUrl;
  final String apiKey;
  final http.Client _client;

  static const endpoints = {
    'sales': '/api/sync/sales',
    'payments': '/api/sync/payments',
    'stock_movements': '/api/sync/stock',
    'expenses': '/api/sync/expenses',
    'customers': '/api/sync/customers',
    'products': '/api/sync/products',
    'suppliers': '/api/sync/suppliers',
    'supplier_bills': '/api/sync/supplier-bills',
    'supplier_payments': '/api/sync/supplier-payments',
  };

  @override
  Future<void> send(SyncQueueItem item) async {
    final path = endpoints[item.entityType];
    if (path == null) throw ApiException(400, 'Unknown entity type ${item.entityType}');
    // Same key on every retry so the server can ignore duplicates.
    final key = '${item.entityType}:${item.entityId}:${item.id}';
    try {
      final res = await _client
          .post(
            Uri.parse('$baseUrl$path'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (apiKey.isNotEmpty) 'Authorization': 'Bearer $apiKey',
              if (apiKey.isNotEmpty) 'X-API-Key': apiKey,
              'Idempotency-Key': key,
            },
            body: jsonEncode({
              'client_ref': key,
              'entity_type': item.entityType,
              'entity_id': item.entityId,
              'action': item.action.name,
              'created_at': item.createdAt.toIso8601String(),
              'data': jsonDecode(item.payloadJson),
            }),
          )
          .timeout(const Duration(seconds: 20));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        final body = res.body.length > 200 ? res.body.substring(0, 200) : res.body;
        throw ApiException(res.statusCode, body.isEmpty ? 'Request failed' : body);
      }
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(null, 'Timed out');
    } on SocketException catch (e) {
      throw ApiException(null, 'No connection (${e.message})');
    } on http.ClientException catch (e) {
      throw ApiException(null, 'No connection (${e.message})');
    } on FormatException catch (e) {
      throw ApiException(null, 'Bad address (${e.message})');
    }
  }
}

class SyncResult {
  final int sent;
  final int failed; // rejected or errored this run
  final int waiting; // skipped: still backing off
  final String? error; // why the run stopped early
  final bool notConfigured;
  const SyncResult({
    this.sent = 0,
    this.failed = 0,
    this.waiting = 0,
    this.error,
    this.notConfigured = false,
  });

  String get message {
    if (notConfigured) return 'Add your accounting system address in Settings first.';
    if (error != null) {
      return sent > 0
          ? 'Sent $sent, then stopped: $error. The rest will retry automatically.'
          : 'Could not sync: $error. Your data is safe and will retry automatically.';
    }
    if (sent == 0 && failed == 0 && waiting == 0) return 'Everything is already synced.';
    final parts = <String>['Sent $sent'];
    if (failed > 0) parts.add('$failed rejected (will retry)');
    if (waiting > 0) parts.add('$waiting waiting to retry');
    return parts.join(' • ');
  }
}

/// Reads the queue in order and sends each item. Never deletes anything unless
/// the server accepted it.
class SyncService {
  SyncService({required this.store, required this.api});
  final SyncStore store;
  final AccountingApi api;

  /// Wait before retrying an item that failed [attempts] times:
  /// 1, 2, 4, 8 … minutes, never more than 6 hours.
  static Duration backoff(int attempts) {
    if (attempts <= 0) return Duration.zero;
    final minutes = 1 << (attempts - 1).clamp(0, 9);
    return Duration(minutes: minutes > 360 ? 360 : minutes);
  }

  static bool isDue(SyncQueueItem item, DateTime now) {
    final last = item.lastAttemptAt;
    if (last == null || item.attempts <= 0) return true;
    return !now.isBefore(last.add(backoff(item.attempts)));
  }

  /// [force] (manual Sync button) ignores the backoff wait.
  Future<SyncResult> run({bool force = false, DateTime? now, int limit = 200}) async {
    final clock = now ?? DateTime.now();
    final items = await store.pending(limit: limit);
    var sent = 0, failed = 0, waiting = 0;
    for (final item in items) {
      if (!force && !isDue(item, clock)) {
        waiting++;
        continue;
      }
      try {
        await api.send(item);
        await store.markSuccess(item);
        sent++;
      } on ApiException catch (e) {
        await store.markFailure(item, e.toString());
        failed++;
        if (e.retryLater) {
          // offline / server down: stop here, keep the order, try later
          return SyncResult(sent: sent, failed: failed, waiting: waiting, error: e.toString());
        }
      }
    }
    return SyncResult(sent: sent, failed: failed, waiting: waiting);
  }
}
