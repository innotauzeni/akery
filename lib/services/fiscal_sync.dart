import '../core/constants.dart';
import '../data/product_repository.dart';
import '../data/settings_repository.dart';
import '../models/product.dart';
import 'fiscal_api.dart';

/// How ready the products are for Fiscal (shown before sending).
class FiscalReadiness {
  final int total;
  final int missingHs; // no valid HS code
  final int missingVat; // VAT % not set
  final int neverSent;
  final int withoutCost; // cannot carry opening stock without a cost price
  const FiscalReadiness(this.total, this.missingHs, this.missingVat, this.neverSent, this.withoutCost);
}

/// Turns Akery products into the rows Fiscal's item import understands.
class FiscalMapper {
  static String currencyOrDefault(String? c) {
    final v = (c ?? '').trim().toUpperCase();
    return RegExp(r'^[A-Z]{3}$').hasMatch(v) ? v : 'USD';
  }

  static FiscalReadiness readiness(List<Product> ps) => FiscalReadiness(
        ps.length,
        ps.where((p) => !Product.isValidHsCode(p.hsCode)).length,
        ps.where((p) => p.taxPercent == null).length,
        ps.where((p) => p.fiscalSyncedAt == null).length,
        ps.where((p) => p.costPrice <= 0).length,
      );

  /// Does this product carry opening stock in this push?
  /// Only the first time it is sent (Fiscal ADDS opening stock to what it already holds,
  /// so sending it twice would double it), and only with a cost price (Fiscal needs one).
  static bool carriesOpeningStock(Product p, bool openingStock) =>
      openingStock && p.fiscalSyncedAt == null && p.quantityInStock > 0 && p.costPrice > 0;

  /// One row per product. The code is the barcode when there is one, otherwise `AK-<id>`;
  /// it stays the same on every push, so Fiscal updates the same item instead of adding a copy.
  static List<Map<String, Object?>> rows(
    List<Product> products, {
    bool openingStock = false,
    String currency = 'USD',
  }) {
    final cur = currencyOrDefault(currency);
    final usedCodes = <String>{};
    final nameCount = <String, int>{};
    for (final p in products) {
      final k = p.displayName.trim().toLowerCase();
      nameCount[k] = (nameCount[k] ?? 0) + 1;
    }
    final rows = <Map<String, Object?>>[];
    for (final p in products) {
      var code = (p.barcode ?? '').trim();
      if (code.isEmpty || code.length > 40 || usedCodes.contains(code.toLowerCase())) code = 'AK-${p.id}';
      while (usedCodes.contains(code.toLowerCase())) {
        code = '$code-x';
      }
      usedCodes.add(code.toLowerCase());

      var name = p.displayName.trim();
      if ((nameCount[name.toLowerCase()] ?? 0) > 1) name = '$name (#${p.id})';

      final hs = (p.hsCode ?? '').trim();
      final opening = carriesOpeningStock(p, openingStock);
      rows.add({
        'code': code,
        'name': name,
        'category': p.category,
        'unit': p.unit,
        if ((p.barcode ?? '').trim().isNotEmpty) 'barcode': p.barcode!.trim(),
        if (Product.isValidHsCode(hs)) 'hsCode': hs,
        'sellingPrice': p.sellingPrice / 100,
        'currency': cur,
        if (p.taxPercent != null) 'taxPercent': p.taxPercent,
        if (p.costPrice > 0) 'cost': p.costPrice / 100,
        'reorderLevel': p.lowStockLevel,
        if (opening) 'openingQuantity': p.quantityInStock,
      });
    }
    return rows;
  }
}

class PushOutcome {
  final ItemPushResult result;
  final int sent;
  final int openingSent;
  const PushOutcome(this.result, this.sent, this.openingSent);
}

/// Pushes Akery's products to Fiscal, and brings in items that only exist on Fiscal.
/// Akery is the source of truth for what it sends: details of items it sends overwrite
/// the same item on Fiscal. Stock quantities are only sent once, as opening stock, and
/// only when you ask for it.
class FiscalSyncService {
  FiscalSyncService({required this.api, ProductRepository? products, SettingsRepository? settings})
      : _products = products ?? ProductRepository(),
        _settings = settings ?? SettingsRepository();

  final FiscalApi api;
  final ProductRepository _products;
  final SettingsRepository _settings;

  /// Dry run: nothing is changed on Fiscal.
  Future<ItemCheck> check({bool openingStock = false, String currency = 'USD', DateTime? date}) async {
    final products = await _products.getAll();
    if (products.isEmpty) return const ItemCheck(problems: ['There are no products to send yet.']);
    return api.checkItems(
      FiscalMapper.rows(products, openingStock: openingStock, currency: currency),
      date: date ?? DateTime.now(),
    );
  }

  /// Sends every product. On success they are marked as sent.
  Future<PushOutcome> push({bool openingStock = false, String currency = 'USD', DateTime? date}) async {
    final products = await _products.getAll();
    if (products.isEmpty) throw const FiscalException(null, 'NOTHING_TO_SEND', 'There are no products to send yet.');
    final rows = FiscalMapper.rows(products, openingStock: openingStock, currency: currency);
    final result = await api.importItems(rows, date: date ?? DateTime.now());
    await _products.markFiscalSynced([for (final p in products) p.id!]);
    await _settings.set(SK.fiscalLastPush, DateTime.now().toIso8601String());
    final opening = products.where((p) => FiscalMapper.carriesOpeningStock(p, openingStock)).length;
    return PushOutcome(result, products.length, opening);
  }

  // ---------- bring in items that exist only on Fiscal ----------

  static String _key(String s) => s.trim().toLowerCase();

  /// Fiscal items that Akery does not have yet. An item counts as already here when its
  /// code is one of Akery's product codes (barcode or `AK-<id>`), its barcode matches,
  /// or its name matches a product's name (with size).
  static List<FiscalItem> missingHere(List<FiscalItem> fiscal, List<Product> mine) {
    final codes = <String>{};
    final names = <String>{};
    for (final p in mine) {
      codes.add('ak-${p.id}');
      if ((p.barcode ?? '').trim().isNotEmpty) codes.add(_key(p.barcode!));
      names.add(_key(p.displayName));
      names.add(_key(p.name));
    }
    return [
      for (final f in fiscal)
        if (f.isActive &&
            f.name.trim().length >= 2 &&
            !(f.code != null && codes.contains(_key(f.code!))) &&
            !((f.barcode ?? '').trim().isNotEmpty && codes.contains(_key(f.barcode!))) &&
            !names.contains(_key(f.name)))
          f
    ];
  }

  Future<List<FiscalItem>> previewPull() async =>
      missingHere(await api.items(), await _products.getAll());

  /// Creates Akery products from [items]. Their stock on Fiscal becomes the starting stock here.
  Future<int> pull(List<FiscalItem> items) async {
    final cats = <String>{...await _categories()};
    var catsChanged = false;
    var created = 0;
    for (final f in items) {
      var category = (f.category ?? '').trim();
      if (category.isEmpty) category = 'Other';
      final known = cats.where((c) => c.toLowerCase() == category.toLowerCase());
      if (known.isEmpty) {
        cats.add(category);
        catsChanged = true;
      } else {
        category = known.first;
      }
      final now = DateTime.now();
      final cost = f.lastCost > 0 ? f.lastCost : f.averageCost;
      await _products.insert(Product(
        name: f.name.trim(),
        category: category,
        costPrice: (cost * 100).round(),
        sellingPrice: (f.unitPrice * 100).round(),
        quantityInStock: f.trackStock ? f.onHand.round().clamp(0, 1000000) : 0,
        lowStockLevel: f.reorderLevel.round().clamp(0, 1000000),
        barcode: (f.barcode ?? '').trim().isEmpty ? null : f.barcode!.trim(),
        createdAt: now,
        updatedAt: now,
        hsCode: Product.isValidHsCode(f.hsCode) ? f.hsCode!.trim() : null,
        taxPercent: f.taxPercent,
        fiscalSyncedAt: now, // it came from Fiscal: its stock must never be sent back as opening stock
      ));
      created++;
    }
    if (catsChanged) await _settings.set(SK.categories, cats.join(','));
    return created;
  }

  Future<List<String>> _categories() async {
    final s = await _settings.get(SK.categories);
    if (s == null || s.trim().isEmpty) return defaultCategories;
    return s.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }
}
