import '../core/constants.dart';

class SyncQueueItem {
  final int? id;
  final String entityType; // table name e.g. 'sales'
  final int entityId;
  final SyncAction action;
  final String payloadJson;
  final DateTime createdAt;
  final int attempts;
  final String? lastError;
  final DateTime? lastAttemptAt;

  const SyncQueueItem({
    this.id,
    required this.entityType,
    required this.entityId,
    required this.action,
    required this.payloadJson,
    required this.createdAt,
    this.attempts = 0,
    this.lastError,
    this.lastAttemptAt,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'entity_type': entityType,
        'entity_id': entityId,
        'action': action.name,
        'payload_json': payloadJson,
        'created_at': createdAt.toIso8601String(),
        'attempts': attempts,
        'last_error': lastError,
        'last_attempt_at': lastAttemptAt?.toIso8601String(),
      };

  factory SyncQueueItem.fromMap(Map<String, Object?> m) => SyncQueueItem(
        id: m['id'] as int?,
        entityType: m['entity_type'] as String,
        entityId: m['entity_id'] as int,
        action: enumByName(SyncAction.values, m['action'] as String?) ?? SyncAction.update,
        payloadJson: m['payload_json'] as String,
        createdAt: DateTime.parse(m['created_at'] as String),
        attempts: m['attempts'] as int,
        lastError: m['last_error'] as String?,
        lastAttemptAt: m['last_attempt_at'] == null
            ? null
            : DateTime.tryParse(m['last_attempt_at'] as String),
      );
}
