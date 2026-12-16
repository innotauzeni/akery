import '../core/currency.dart';
import '../data/customer_repository.dart';
import '../data/expense_repository.dart';
import '../data/product_repository.dart';
import '../data/sale_repository.dart';
import '../models/product.dart';

/// Plain numbers about the shop, already summed. Kept separate so the text can be tested.
class SnapshotData {
  SnapshotData({
    required this.shopName,
    required this.now,
    required this.products,
    required this.sales30,
    required this.salesToday,
    required this.profitToday,
    required this.sales7,
    required this.profit7,
    required this.salesMonth,
    required this.profitMonth,
    required this.expensesMonth,
    required this.debtors,
    this.shareNames = false,
  });
  final String shopName;
  final DateTime now;
  final List<Product> products;
  final Map<int, ProductSales> sales30;
  final int salesToday, profitToday, sales7, profit7, salesMonth, profitMonth, expensesMonth;
  final List<CustomerBalance> debtors;
  final bool shareNames;
}

/// A short, plain-text summary of the shop that is sent to the AI with each question.
/// Never includes phone numbers, emails, addresses or notes. Customer names only when the owner allows it.
class BusinessSnapshot {
  static const maxProducts = 80;
  static const maxDebtors = 10;

  static String build(SnapshotData d) {
    String m(int c) => Money.format(c);
    final b = StringBuffer()
      ..writeln('SHOP: ${d.shopName.isEmpty ? 'My shop' : d.shopName}. Today is ${_date(d.now)}. Money is in ${Money.symbol}.')
      ..writeln('SALES: today ${m(d.salesToday)} (profit ${m(d.profitToday)}); last 7 days ${m(d.sales7)} (profit ${m(d.profit7)}); '
          'this month ${m(d.salesMonth)} (profit ${m(d.profitMonth)}); expenses this month ${m(d.expensesMonth)}.');

    final owing = d.debtors.where((x) => x.totalOwing > 0).toList();
    final totalOwing = owing.fold<int>(0, (a, x) => a + x.totalOwing);
    b.writeln('CREDIT: ${owing.length} customers owe ${m(totalOwing)} in total.');
    for (var i = 0; i < owing.length && i < maxDebtors; i++) {
      final x = owing[i];
      final who = d.shareNames ? x.customer.name : 'Customer ${i + 1}';
      b.writeln('  - $who owes ${m(x.totalOwing)}${x.overdue > 0 ? ' (${m(x.overdue)} overdue)' : ''}');
    }

    // Products that sold or are low first, so the cap never hides what matters.
    final ps = [...d.products]..sort((a, c) {
        final sa = d.sales30[a.id]?.quantity ?? 0;
        final sc = d.sales30[c.id]?.quantity ?? 0;
        return sc.compareTo(sa);
      });
    final shown = ps.take(maxProducts).toList();
    b.writeln('PRODUCTS (${d.products.length} in total${d.products.length > shown.length ? ', showing the ${shown.length} that sell most' : ''}). '
        'Format: name | in stock | low-stock level | cost each | price each | sold in last 30 days | profit from them');
    for (final p in shown) {
      final s = d.sales30[p.id];
      b.writeln('  - ${p.displayName}${p.hasPack ? ' [bought in ${pluralize(p.packLabel, 2)} of ${p.packSize}]' : ''} | ${p.quantityInStock} ${p.unit} | '
          '${p.lowStockLevel} | ${m(p.costPrice)} | ${m(p.sellingPrice)} | ${s?.quantity ?? 0} | ${m(s?.profit ?? 0)}');
    }
    return b.toString();
  }

  static String _date(DateTime t) =>
      '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  /// Reads the database and builds the text.
  static Future<String> load({
    required SaleRepository sales,
    required ProductRepository products,
    required CustomerRepository customers,
    required ExpenseRepository expenses,
    required String shopName,
    required bool shareNames,
    DateTime? now,
  }) async {
    final n = now ?? DateTime.now();
    final tomorrow = DateTime(n.year, n.month, n.day).add(const Duration(days: 1));
    final today = DateTime(n.year, n.month, n.day);
    final week = tomorrow.subtract(const Duration(days: 7));
    final month = DateTime(n.year, n.month, 1);
    final back30 = tomorrow.subtract(const Duration(days: 30));
    final ps = await sales.productSales(back30, tomorrow);
    return build(SnapshotData(
      shopName: shopName,
      now: n,
      products: await products.getAll(),
      sales30: {for (final s in ps) s.productId: s},
      salesToday: await sales.salesTotal(today, tomorrow),
      profitToday: await sales.grossProfit(today, tomorrow),
      sales7: await sales.salesTotal(week, tomorrow),
      profit7: await sales.grossProfit(week, tomorrow),
      salesMonth: await sales.salesTotal(month, tomorrow),
      profitMonth: await sales.grossProfit(month, tomorrow),
      expensesMonth: await expenses.totalBetween(month, tomorrow),
      debtors: await customers.withBalances(),
      shareNames: shareNames,
    ));
  }

  static const systemPrompt =
      'You are a friendly business advisor for a small shop owner (perfume, foam bath, roll-ons, clothes and similar goods). '
      'Use only the shop data given below and the conversation; if the data does not answer a question, say so and suggest what to record. '
      'Give short, practical answers in simple words with specific products, quantities and amounts. '
      'When suggesting what to buy, base it on how fast items sell and how much is left, and keep prices and margins realistic. '
      'Do not invent numbers. Use plain text with short lines and simple "-" bullets, no tables.';
}
