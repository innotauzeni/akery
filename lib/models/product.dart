/// What a single item is counted in.
const productUnits = [
  'each', 'piece', 'pair', 'pack', 'case', 'carton', 'dozen', 'bag', 'box', 'bottle', 'can', 'sachet', 'roll', 'set',
  'gram', 'kg', 'tonne', 'ml', 'litre', 'metre',
];

/// What a bulk pack is called when you buy by the case / carton / box.
const packNames = [
  'case', 'carton', 'box', 'pack', 'packet', 'crate', 'bale', 'bag', 'sack', 'bundle', 'tray', 'dozen', 'drum', 'roll',
];

/// Words that stay the same for 1 or many (abbreviations and "each").
const _sameWords = {'each', 'kg', 'ml', 'g', 'l', 'm', 'cm', 'mm'};

/// "bottle" -> "bottles", "box" -> "boxes"; "kg", "ml" and "each" never change.
String pluralize(String word, int n) {
  if (n == 1 || _sameWords.contains(word) || word.endsWith('s')) return word;
  if (word.endsWith('x') || word.endsWith('ch') || word.endsWith('sh')) return '${word}es';
  return '${word}s';
}

class Product {
  final int? id;
  final String name;
  final String category;
  final String? sizeOrVariant;
  final int costPrice; // cents, per ONE item
  final int sellingPrice; // cents, per ONE item
  final int quantityInStock; // always counted in single items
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

  /// What one item is counted in: each, pair, bottle, kg ...
  final String unit;

  /// Buying in bulk: "case", "carton"... and how many single items are in one.
  /// Stock, price and cost are always per single item; the pack is for buying and counting.
  final String? packName;
  final int packSize; // items in one pack; 1 = not sold/bought in packs
  final int? packCost; // cents paid for ONE whole pack (cost per item is worked out from it)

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
    this.unit = 'each',
    this.packName,
    this.packSize = 1,
    this.packCost,
  });

  bool get isLowStock => quantityInStock <= lowStockLevel;

  /// "Roll-on 50ml" – the name together with its size / variant.
  String get displayName =>
      (sizeOrVariant == null || sizeOrVariant!.trim().isEmpty) ? name : '$name ${sizeOrVariant!.trim()}';

  bool get hasPack => packSize > 1;

  /// "case", "carton"... (or "pack" when no name was chosen).
  String get packLabel => (packName == null || packName!.trim().isEmpty) ? 'pack' : packName!.trim();

  /// "bottle" -> "bottles" when there is more than one. "each" and "kg" stay as they are.
  String unitLabel(int n) => pluralize(unit, n);

  static String _plural(String word, int n) => pluralize(word, n);

  /// "Case of 12".
  String get packDescription => '${packLabel[0].toUpperCase()}${packLabel.substring(1)} of $packSize';

  /// Stock shown in packs: "9 cases + 4 each". Plain "108 each" when the product has no pack.
  String stockAsPacks([int? qty]) {
    final q = qty ?? quantityInStock;
    if (!hasPack) return '$q ${unitLabel(q)}';
    final packs = q ~/ packSize;
    final loose = q % packSize;
    final parts = <String>[];
    if (packs > 0 || loose == 0) parts.add('$packs ${_plural(packLabel, packs)}');
    if (loose > 0) parts.add('$loose ${unitLabel(loose)}');
    return parts.join(' + ');
  }

  /// Cost of one item when a whole pack costs [packCost] cents (rounded to the nearest cent).
  static int costEach(int packCost, int packSize) => packSize <= 1 ? packCost : (packCost / packSize).round();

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
    String? unit,
    String? packName,
    int? packSize,
    int? packCost,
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
        unit: unit ?? this.unit,
        packName: packName ?? this.packName,
        packSize: packSize ?? this.packSize,
        packCost: packCost ?? this.packCost,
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
        'unit': unit,
        'pack_name': packName,
        'pack_size': packSize,
        'pack_cost': packCost,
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
        unit: (m['unit'] as String?) ?? 'each',
        packName: m['pack_name'] as String?,
        packSize: (m['pack_size'] as int?) ?? 1,
        packCost: m['pack_cost'] as int?,
      );
}
