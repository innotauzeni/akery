import '../core/constants.dart';
import '../core/csv.dart';
import '../core/currency.dart';
import '../data/customer_repository.dart';
import '../data/product_repository.dart';
import '../data/sale_repository.dart';
import '../data/settings_repository.dart';
import '../models/customer.dart';
import '../models/product.dart';

class ImportResult {
  int created = 0;
  int updated = 0;
  int skipped = 0;
  int openingBalances = 0;
  final List<String> errors = [];

  int get total => created + updated + skipped;

  String get summary {
    final parts = <String>[];
    if (created > 0) parts.add('$created added');
    if (updated > 0) parts.add('$updated updated');
    if (openingBalances > 0) parts.add('$openingBalances balances brought forward');
    if (skipped > 0) parts.add('$skipped skipped');
    return parts.isEmpty ? 'Nothing was imported.' : parts.join(' • ');
  }
}

/// Imports products and customers from a CSV file (made in Excel / Google
/// Sheets, or exported earlier from this app). Money columns are in normal
/// units (12.50), not cents. Headers are matched loosely, e.g. "Selling Price",
/// "selling_price" and "price" all work.
class CsvImportService {
  CsvImportService({
    ProductRepository? products,
    CustomerRepository? customers,
    SaleRepository? sales,
    SettingsRepository? settings,
  })  : _products = products ?? ProductRepository(),
        _customers = customers ?? CustomerRepository(),
        _sales = sales ?? SaleRepository(),
        _settings = settings ?? SettingsRepository();

  final ProductRepository _products;
  final CustomerRepository _customers;
  final SaleRepository _sales;
  final SettingsRepository _settings;

  static const _maxErrors = 20;

  /// How many data rows (excluding the header) the file has.
  static int rowCount(String csv) => Csv.parseWithHeader(csv).$2.length;

  static String? _pick(Map<String, String> r, List<String> names) {
    for (final n in names) {
      final v = r[n];
      if (v != null && v.trim().isNotEmpty) return v.trim();
    }
    return null;
  }

  static String _digits(String? s) => (s ?? '').replaceAll(RegExp(r'[^0-9]'), '');

  void _error(ImportResult res, int row, String msg) {
    res.skipped++;
    if (res.errors.length < _maxErrors) res.errors.add('Row $row: $msg');
  }

  // ───────────────────────── products ─────────────────────────

  /// New product -> created with its quantity as opening stock.
  /// Existing product (same barcode, or same name + size) -> prices / category /
  /// low-stock level are updated; its stock is NOT changed.
  Future<ImportResult> importProducts(String csv) async {
    final res = ImportResult();
    final (headers, rows) = Csv.parseWithHeader(csv);
    if (!headers.contains('name') && !headers.contains('product')) {
      res.errors.add('The first row must have a "name" column. Use the template.');
      return res;
    }
    final existing = await _products.getAll();
    final byBarcode = {
      for (final p in existing)
        if ((p.barcode ?? '').isNotEmpty) p.barcode!: p
    };
    String key(String name, String? variant) =>
        '${name.trim().toLowerCase()}|${(variant ?? '').trim().toLowerCase()}';
    final byName = {for (final p in existing) key(p.name, p.sizeOrVariant): p};

    final categories = <String>{...await _loadCategories()};
    var categoriesChanged = false;

    for (var i = 0; i < rows.length; i++) {
      final r = rows[i];
      final line = i + 2; // +1 header, +1 to be 1-based
      final name = _pick(r, ['name', 'product', 'product_name']);
      if (name == null) {
        _error(res, line, 'name is missing');
        continue;
      }
      final variant = _pick(r, ['size_or_variant', 'variant', 'size']);
      var cost = Money.parse(_pick(r, ['cost_price', 'cost', 'buying_price']) ?? '0') ?? 0;
      final unitRaw = _pick(r, ['unit', 'uom', 'unit_of_measure'])?.toLowerCase();
      final unit = unitRaw ?? 'each';
      final packName = _pick(r, ['pack_name', 'pack', 'case_name'])?.toLowerCase();
      final packSizeText = _pick(r, ['pack_size', 'items_per_pack', 'units_per_pack']);
      final packSize = packSizeText == null ? 1 : int.tryParse(packSizeText.replaceAll(RegExp(r'[^0-9]'), ''));
      if (packSize == null || packSize < 1) {
        _error(res, line, 'pack_size "$packSizeText" must be a whole number (items in one pack)');
        continue;
      }
      final packCost = Money.parse(_pick(r, ['pack_cost', 'cost_per_pack', 'case_cost']) ?? '');
      // cost of one item from the pack cost, when only the pack cost is given
      if (cost == 0 && packCost != null && packSize > 1) cost = Product.costEach(packCost, packSize);
      final price =
          Money.parse(_pick(r, ['selling_price', 'price', 'selling']) ?? '0') ?? 0;
      final qtyText = _pick(r, ['quantity', 'qty', 'stock', 'quantity_in_stock']) ?? '0';
      final qty = int.tryParse(qtyText.replaceAll(RegExp(r'[^0-9\-]'), ''));
      if (qty == null || qty < 0) {
        _error(res, line, 'quantity "$qtyText" is not a whole number');
        continue;
      }
      final low = int.tryParse(
              (_pick(r, ['low_stock_level', 'low_stock', 'reorder_level']) ?? '5')
                  .replaceAll(RegExp(r'[^0-9]'), '')) ??
          5;
      final barcode = _pick(r, ['barcode']);
      final hs = _pick(r, ['hs_code', 'hs', 'hscode', 'hs_code_']);
      if (hs != null && !Product.isValidHsCode(hs)) {
        _error(res, line, 'HS code "$hs" must be 4, 6 or 8 digits');
        continue;
      }
      final taxText = _pick(r, ['tax_percent', 'vat', 'vat_percent', 'tax']);
      final tax = taxText == null ? null : double.tryParse(taxText.replaceAll('%', '').replaceAll(',', '.').trim());
      if (taxText != null && (tax == null || tax < 0 || tax > 100)) {
        _error(res, line, 'VAT "$taxText" must be a number from 0 to 100');
        continue;
      }
      var category = _pick(r, ['category']) ?? 'Other';
      final known = categories.where((c) => c.toLowerCase() == category.toLowerCase());
      if (known.isEmpty) {
        categories.add(category);
        categoriesChanged = true;
      } else {
        category = known.first;
      }

      final match = (barcode != null ? byBarcode[barcode] : null) ?? byName[key(name, variant)];
      try {
        final now = DateTime.now();
        if (match != null) {
          await _products.update(match.copyWith(
            category: category,
            sizeOrVariant: variant ?? match.sizeOrVariant,
            costPrice: cost,
            sellingPrice: price,
            lowStockLevel: low,
            barcode: barcode ?? match.barcode,
            // pack and unit are only changed when the file has those columns
            unit: unitRaw,
            packName: packSizeText == null ? null : packName,
            packSize: packSizeText == null ? null : packSize,
            packCost: packSizeText == null ? null : packCost,
            hsCode: hs ?? match.hsCode,
            taxPercent: tax ?? match.taxPercent,
          ));
          res.updated++;
        } else {
          final id = await _products.insert(Product(
            name: name,
            category: category,
            sizeOrVariant: variant,
            costPrice: cost,
            sellingPrice: price,
            quantityInStock: qty,
            lowStockLevel: low,
            barcode: barcode,
            hsCode: hs,
            taxPercent: tax,
            unit: unit,
            packName: packSize > 1 ? packName : null,
            packSize: packSize,
            packCost: packSize > 1 ? packCost : null,
            createdAt: now,
            updatedAt: now,
          ));
          final created = await _products.getById(id);
          if (created != null) {
            byName[key(name, variant)] = created;
            if (barcode != null) byBarcode[barcode] = created;
          }
          res.created++;
        }
      } catch (e) {
        _error(res, line, '$e');
      }
    }
    if (categoriesChanged) await _settings.set(SK.categories, categories.join(','));
    return res;
  }

  Future<List<String>> _loadCategories() async {
    final s = await _settings.get(SK.categories);
    if (s == null || s.trim().isEmpty) return defaultCategories;
    return s.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }

  // ───────────────────────── customers ─────────────────────────

  /// New customer -> created; if `balance_owing` > 0 it becomes a balance brought
  /// forward (due on `due_date`, or today + the default credit days).
  /// Existing customer (same phone, or same name) -> contact details updated;
  /// balances are NOT touched, so importing the same file twice is safe.
  Future<ImportResult> importCustomers(String csv) async {
    final res = ImportResult();
    final (headers, rows) = Csv.parseWithHeader(csv);
    if (!headers.contains('name') && !headers.contains('customer')) {
      res.errors.add('The first row must have a "name" column. Use the template.');
      return res;
    }
    final settings = await _settings.all();
    final creditDays = int.tryParse(settings[SK.creditDays] ?? '') ?? defaultCreditDays;
    final existing = await _customers.getAll();
    final byPhone = {
      for (final c in existing)
        if (_digits(c.phone).isNotEmpty) _digits(c.phone): c
    };
    final byName = {for (final c in existing) c.name.trim().toLowerCase(): c};

    for (var i = 0; i < rows.length; i++) {
      final r = rows[i];
      final line = i + 2;
      final name = _pick(r, ['name', 'customer', 'customer_name']);
      if (name == null) {
        _error(res, line, 'name is missing');
        continue;
      }
      final phone = _pick(r, ['phone', 'phone_number', 'mobile']);
      final whatsapp = _pick(r, ['whatsapp', 'whatsapp_number']);
      final email = _pick(r, ['email']);
      final notes = _pick(r, ['notes']);
      final balanceText = _pick(r, ['balance_owing', 'balance', 'owing', 'amount_owing']);
      final balance = balanceText == null ? 0 : (Money.parse(balanceText) ?? -1);
      if (balance < 0) {
        _error(res, line, 'balance "$balanceText" is not a number');
        continue;
      }
      DateTime? due;
      final dueText = _pick(r, ['due_date', 'due']);
      if (dueText != null) {
        due = DateTime.tryParse(dueText);
        if (due == null) {
          _error(res, line, 'due_date "$dueText" must look like 2026-12-31');
          continue;
        }
      }

      final match = (_digits(phone).isNotEmpty ? byPhone[_digits(phone)] : null) ??
          byName[name.toLowerCase()];
      try {
        if (match != null) {
          await _customers.update(Customer(
            id: match.id,
            name: match.name,
            phone: phone ?? match.phone,
            whatsappNumber: whatsapp ?? match.whatsappNumber,
            email: email ?? match.email,
            notes: notes ?? match.notes,
            createdAt: match.createdAt,
          ));
          res.updated++;
        } else {
          final id = await _customers.insert(Customer(
            name: name,
            phone: phone,
            whatsappNumber: whatsapp ?? phone,
            email: email,
            notes: notes,
            createdAt: DateTime.now(),
          ));
          final created = await _customers.getById(id);
          if (created != null) {
            byName[name.toLowerCase()] = created;
            if (_digits(phone).isNotEmpty) byPhone[_digits(phone)] = created;
          }
          res.created++;
          if (balance > 0) {
            await _sales.createOpeningBalance(
              customerId: id,
              amount: balance,
              dueDate: due ?? DateTime.now().add(Duration(days: creditDays)),
            );
            res.openingBalances++;
          }
        }
      } catch (e) {
        _error(res, line, '$e');
      }
    }
    return res;
  }
}
