import '../core/constants.dart';

class StockMovement {
  final int? id;
  final int productId;
  final MovementType type;
  final int quantity; // signed: + adds stock, - removes stock
  final int costPrice; // cents
  final DateTime date;
  final String? note;
  final bool synced;

  const StockMovement({
    this.id,
    required this.productId,
    required this.type,
    required this.quantity,
    this.costPrice = 0,
    required this.date,
    this.note,
    this.synced = false,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'product_id': productId,
        'type': type.name,
        'quantity': quantity,
        'cost_price': costPrice,
        'date': date.toIso8601String(),
        'note': note,
        'synced': synced ? 1 : 0,
      };

  factory StockMovement.fromMap(Map<String, Object?> m) => StockMovement(
        id: m['id'] as int?,
        productId: m['product_id'] as int,
        type: enumByName(MovementType.values, m['type'] as String?) ?? MovementType.adjustment,
        quantity: m['quantity'] as int,
        costPrice: m['cost_price'] as int,
        date: DateTime.parse(m['date'] as String),
        note: m['note'] as String?,
        synced: (m['synced'] as int? ?? 0) == 1,
      );
}
