import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'constants.dart';

/// Single SQLite file; all data lives here first (offline-first).
class DbHelper {
  DbHelper._([this._customPath]);
  static final DbHelper instance = DbHelper._();

  /// A helper on its own database file (used by tests).
  factory DbHelper.forPath(String path) => DbHelper._(path);

  static const _dbName = 'shop_tracker.db';

  /// Current schema version. Backups from a newer version are refused.
  static const schemaVersion = 7;

  final String? _customPath;
  Database? _db;

  Future<Database> get database async => _db ??= await _open();

  Future<String> get path async =>
      _customPath ?? p.join(await getDatabasesPath(), _dbName);

  Future<Database> _open() async {
    return openDatabase(
      await path,
      version: schemaVersion,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, v) => _migrate(db, 0, v),
      onUpgrade: _migrate,
    );
  }

  /// Close (needed before backup/restore of the db file).
  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  /// Versioned migrations. Add `if (from < 2) {...}` blocks for future changes.
  Future<void> _migrate(Database db, int from, int to) async {
    if (from < 1) await _v1(db);
    if (from < 2) await _v2(db);
    if (from < 3) await _v3(db);
    if (from < 4) await _v4(db);
    if (from < 5) await _v5(db);
    if (from < 6) await _v6(db);
    if (from < 7) await _v7(db);
  }

  /// v7: suppliers, what you owe them (bills) and what you paid (supplier payments).
  Future<void> _v7(Database db) async {
    await db.execute('''
      CREATE TABLE ${T.suppliers}(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        notes TEXT,
        created_at TEXT NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )''');
    await db.execute('''
      CREATE TABLE ${T.supplierBills}(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        supplier_id INTEGER NOT NULL REFERENCES ${T.suppliers}(id),
        date TEXT NOT NULL,
        total_amount INTEGER NOT NULL,
        amount_paid INTEGER NOT NULL DEFAULT 0,
        due_date TEXT,
        note TEXT,
        synced INTEGER NOT NULL DEFAULT 0
      )''');
    await db.execute('''
      CREATE TABLE ${T.supplierPayments}(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bill_id INTEGER NOT NULL REFERENCES ${T.supplierBills}(id),
        supplier_id INTEGER NOT NULL REFERENCES ${T.suppliers}(id),
        amount INTEGER NOT NULL,
        date TEXT NOT NULL,
        method TEXT NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )''');
    await db.execute('CREATE INDEX idx_supplier_bills_supplier ON ${T.supplierBills}(supplier_id)');
  }

  /// v6: short usernames, units and packs on products, and product photos (own table, so the
  /// product list never loads image data).
  Future<void> _v6(Database db) async {
    await db.execute('ALTER TABLE ${T.users} ADD COLUMN username TEXT');
    await db.execute(
        'CREATE UNIQUE INDEX idx_users_username ON ${T.users}(username COLLATE NOCASE) WHERE username IS NOT NULL');
    // give existing people a username from the first word of their name (they can change it)
    final used = <String>{};
    for (final r in await db.query(T.users, columns: ['id', 'name'], orderBy: 'id')) {
      final first = RegExp(r'[A-Za-z0-9]+').firstMatch((r['name'] as String?) ?? '')?.group(0)?.toLowerCase();
      if (first != null && first.length >= 3 && first.length <= 20 && used.add(first)) {
        await db.update(T.users, {'username': first}, where: 'id = ?', whereArgs: [r['id']]);
      }
    }
    await db.execute("ALTER TABLE ${T.products} ADD COLUMN unit TEXT NOT NULL DEFAULT 'each'");
    await db.execute('ALTER TABLE ${T.products} ADD COLUMN pack_name TEXT');
    await db.execute('ALTER TABLE ${T.products} ADD COLUMN pack_size INTEGER NOT NULL DEFAULT 1');
    await db.execute('ALTER TABLE ${T.products} ADD COLUMN pack_cost INTEGER');
    await db.execute('''
      CREATE TABLE ${T.productImages}(
        product_id INTEGER PRIMARY KEY REFERENCES ${T.products}(id) ON DELETE CASCADE,
        image BLOB NOT NULL,
        updated_at TEXT NOT NULL
      )''');
  }

  /// v5: fiscal fields on products - HS code, VAT %, and when it was last sent to Fiscal.
  Future<void> _v5(Database db) async {
    await db.execute('ALTER TABLE ${T.products} ADD COLUMN hs_code TEXT');
    await db.execute('ALTER TABLE ${T.products} ADD COLUMN tax_percent REAL');
    await db.execute('ALTER TABLE ${T.products} ADD COLUMN fiscal_synced_at TEXT');
  }

  /// v4: sales.kind - 'sale' or 'opening' (balance brought forward from CSV import).
  Future<void> _v4(Database db) async {
    await db.execute("ALTER TABLE ${T.sales} ADD COLUMN kind TEXT NOT NULL DEFAULT 'sale'");
  }

  /// v3: remember when a sync was last tried (for retry backoff).
  Future<void> _v3(Database db) async {
    await db.execute('ALTER TABLE ${T.syncQueue} ADD COLUMN last_attempt_at TEXT');
  }

  /// v2: app users (owner = back office, staff = front office).
  Future<void> _v2(Database db) async {
    await db.execute('''
      CREATE TABLE ${T.users}(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        role TEXT NOT NULL,
        salt TEXT NOT NULL,
        password_hash TEXT NOT NULL,
        active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL
      )''');
  }

  Future<void> _v1(Database db) async {
    final batch = db.batch();
    batch.execute('''
      CREATE TABLE ${T.products}(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        size_or_variant TEXT,
        cost_price INTEGER NOT NULL DEFAULT 0,
        selling_price INTEGER NOT NULL DEFAULT 0,
        quantity_in_stock INTEGER NOT NULL DEFAULT 0,
        low_stock_level INTEGER NOT NULL DEFAULT 5,
        barcode TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )''');
    batch.execute('''
      CREATE TABLE ${T.customers}(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        whatsapp_number TEXT,
        email TEXT,
        notes TEXT,
        created_at TEXT NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )''');
    batch.execute('''
      CREATE TABLE ${T.sales}(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER REFERENCES ${T.customers}(id),
        date TEXT NOT NULL,
        total_amount INTEGER NOT NULL,
        amount_paid INTEGER NOT NULL DEFAULT 0,
        balance_due INTEGER NOT NULL DEFAULT 0,
        payment_type TEXT NOT NULL,
        due_date TEXT,
        status TEXT NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )''');
    batch.execute('''
      CREATE TABLE ${T.saleItems}(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sale_id INTEGER NOT NULL REFERENCES ${T.sales}(id) ON DELETE CASCADE,
        product_id INTEGER NOT NULL REFERENCES ${T.products}(id),
        quantity INTEGER NOT NULL,
        unit_price INTEGER NOT NULL,
        unit_cost INTEGER NOT NULL
      )''');
    batch.execute('''
      CREATE TABLE ${T.payments}(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sale_id INTEGER NOT NULL REFERENCES ${T.sales}(id),
        customer_id INTEGER REFERENCES ${T.customers}(id),
        amount INTEGER NOT NULL,
        date TEXT NOT NULL,
        method TEXT NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )''');
    batch.execute('''
      CREATE TABLE ${T.stockMovements}(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id INTEGER NOT NULL REFERENCES ${T.products}(id),
        type TEXT NOT NULL,
        quantity INTEGER NOT NULL,
        cost_price INTEGER NOT NULL DEFAULT 0,
        date TEXT NOT NULL,
        note TEXT,
        synced INTEGER NOT NULL DEFAULT 0
      )''');
    batch.execute('''
      CREATE TABLE ${T.expenses}(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        description TEXT NOT NULL,
        amount INTEGER NOT NULL,
        date TEXT NOT NULL,
        category TEXT,
        synced INTEGER NOT NULL DEFAULT 0
      )''');
    batch.execute('''
      CREATE TABLE ${T.remindersLog}(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL REFERENCES ${T.customers}(id),
        sale_id INTEGER REFERENCES ${T.sales}(id),
        channel TEXT NOT NULL,
        message TEXT NOT NULL,
        sent_at TEXT NOT NULL
      )''');
    batch.execute('''
      CREATE TABLE ${T.syncQueue}(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity_type TEXT NOT NULL,
        entity_id INTEGER NOT NULL,
        action TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        created_at TEXT NOT NULL,
        attempts INTEGER NOT NULL DEFAULT 0,
        last_error TEXT
      )''');
    batch.execute('''
      CREATE TABLE ${T.settings}(
        key TEXT PRIMARY KEY,
        value TEXT
      )''');
    batch.execute('CREATE INDEX idx_sales_date ON ${T.sales}(date)');
    batch.execute('CREATE INDEX idx_sales_customer ON ${T.sales}(customer_id)');
    batch.execute('CREATE INDEX idx_items_sale ON ${T.saleItems}(sale_id)');
    batch.execute('CREATE INDEX idx_payments_sale ON ${T.payments}(sale_id)');
    batch.execute('CREATE INDEX idx_moves_product ON ${T.stockMovements}(product_id)');
    await batch.commit(noResult: true);
  }
}
