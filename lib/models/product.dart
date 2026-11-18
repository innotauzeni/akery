class Product {
  final int? id;
  final String name;
  final String category;
  final String? sizeOrVariant;
  final int costPrice; // cents
  final int sellingPrice; // cents
  final int quantityInStock;
  final int lowStockLevel;
  final String? barcode;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// ZIMRA tariff code (4, 6 or 8 digits). Needed to fiscalise VAT-registered sales.
  final String? hsCode;

  /// VAT % for this product (15, 0, ...). Null = not set.
  final double? taxPercent;

  /// When this product was last sent to Fiscal (null = never).
  final DateTime? fiscalSyncedAt;

  const Product({
    this.id,
    required this.name,
    required this.category,
    this.sizeOrVariant,
    required this.costPrice,
    required this.sellingPrice,
    this.quantityInStock = 0,
    this.lowStockLevel = 5,
    this.barcode,
    required this.createdAt,
    required this.updatedAt,
    this.hsCode,
    this.taxPercent,
    this.fiscalSyncedAt,
  });

  bool get isLowStock => quantityInStock <= lowStockLevel;

  /// "Roll-on 50ml" – the name together with its size / variant.
  String get displayName =>
      (sizeOrVariant == null || sizeOrVariant!.trim().isEmpty) ? name : '$name ${sizeOrVariant!.trim()}';

  static final _hsPattern = RegExp(r'^(\d{4}|\d{6}|\d{8})$');

  /// An HS code is 4, 6 or 8 digits.
  static bool isValidHsCode(String? code) => code != null && _hsPattern.hasMatch(code.trim());

  Product copyWith({
    int? id,
    String? name,
    String? category,
    String? sizeOrVariant,
    int? costPrice,
    int? sellingPrice,
    int? quantityInStock,
    int? lowStockLevel,
    String? barcode,
    DateTime? updatedAt,
    String? hsCode,
    double? taxPercent,
    DateTime? fiscalSyncedAt,
  }) =>
      Product(
        id: id ?? this.id,
        name: name ?? this.name,
        category: category ?? this.category,
        sizeOrVariant: sizeOrVariant ?? this.sizeOrVariant,
        costPrice: costPrice ?? this.costPrice,
        sellingPrice: sellingPrice ?? this.sellingPrice,
        quantityInStock: quantityInStock ?? this.quantityInStock,
        lowStockLevel: lowStockLevel ?? this.lowStockLevel,
        barcode: barcode ?? this.barcode,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        hsCode: hsCode ?? this.hsCode,
        taxPercent: taxPercent ?? this.taxPercent,
        fiscalSyncedAt: fiscalSyncedAt ?? this.fiscalSyncedAt,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'category': category,
        'size_or_variant': sizeOrVariant,
        'cost_price': costPrice,
        'selling_price': sellingPrice,
        'quantity_in_stock': quantityInStock,
        'low_stock_level': lowStockLevel,
        'barcode': barcode,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'hs_code': hsCode,
        'tax_percent': taxPercent,
        'fiscal_synced_at': fiscalSyncedAt?.toIso8601String(),
      };

  factory Product.fromMap(Map<String, Object?> m) => Product(
        id: m['id'] as int?,
        name: m['name'] as String,
        category: m['category'] as String,
        sizeOrVariant: m['size_or_variant'] as String?,
        costPrice: m['cost_price'] as int,
        sellingPrice: m['selling_price'] as int,
        quantityInStock: m['quantity_in_stock'] as int,
        lowStockLevel: m['low_stock_level'] as int,
        barcode: m['barcode'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: DateTime.parse(m['updated_at'] as String),
        hsCode: m['hs_code'] as String?,
        taxPercent: (m['tax_percent'] as num?)?.toDouble(),
        fiscalSyncedAt: m['fiscal_synced_at'] == null
            ? null
            : DateTime.tryParse(m['fiscal_synced_at'] as String),
      );
}
