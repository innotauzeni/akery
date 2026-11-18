class SaleItem {
  final int? id;
  final int? saleId;
  final int productId;
  final int quantity;
  final int unitPrice; // cents
  final int unitCost; // cents, copied at time of sale so profit stays correct

  const SaleItem({
    this.id,
    this.saleId,
    required this.productId,
    required this.quantity,
    required this.unitPrice,
    required this.unitCost,
  });

  int get lineTotal => unitPrice * quantity;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        if (saleId != null) 'sale_id': saleId,
        'product_id': productId,
        'quantity': quantity,
        'unit_price': unitPrice,
        'unit_cost': unitCost,
      };

  factory SaleItem.fromMap(Map<String, Object?> m) => SaleItem(
        id: m['id'] as int?,
        saleId: m['sale_id'] as int?,
        productId: m['product_id'] as int,
        quantity: m['quantity'] as int,
        unitPrice: m['unit_price'] as int,
        unitCost: m['unit_cost'] as int,
      );
}
