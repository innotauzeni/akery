import '../core/constants.dart';

class ReminderLog {
  final int? id;
  final int customerId;
  final int? saleId;
  final ReminderChannel channel;
  final String message;
  final DateTime sentAt;

  const ReminderLog({
    this.id,
    required this.customerId,
    this.saleId,
    required this.channel,
    required this.message,
    required this.sentAt,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'customer_id': customerId,
        'sale_id': saleId,
        'channel': channel.name,
        'message': message,
        'sent_at': sentAt.toIso8601String(),
      };

  factory ReminderLog.fromMap(Map<String, Object?> m) => ReminderLog(
        id: m['id'] as int?,
        customerId: m['customer_id'] as int,
        saleId: m['sale_id'] as int?,
        channel: enumByName(ReminderChannel.values, m['channel'] as String?) ??
            ReminderChannel.sms,
        message: m['message'] as String,
        sentAt: DateTime.parse(m['sent_at'] as String),
      );
}
