import 'package:intl/intl.dart';

import '../core/currency.dart';
import '../core/date_range.dart';
import '../data/customer_repository.dart';
import '../data/expense_repository.dart';
import '../data/payment_repository.dart';
import '../data/product_repository.dart';
import '../data/sale_repository.dart';
import '../data/settings_repository.dart';
import '../models/customer.dart';
import 'report_formatter.dart';

/// Builds the data for every report. Pure reading – no UI, so it also runs in
/// the background isolate for the automatic daily summary.
class ReportService {
  ReportService({
    SaleRepository? sales,
    ProductRepository? products,
    CustomerRepository? customers,
    PaymentRepository? payments,
    ExpenseRepository? expenses,
    SettingsRepository? settings,
  })  : _sales = sales ?? SaleRepository(),
        _products = products ?? ProductRepository(),
        _customers = customers ?? CustomerRepository(),
        _payments = payments ?? PaymentRepository(),
        _expenses = expenses ?? ExpenseRepository(),
        _settings = settings ?? SettingsRepository();

  final SaleRepository _sales;
  final ProductRepository _products;
  final CustomerRepository _customers;
  final PaymentRepository _payments;
  final ExpenseRepository _expenses;
  final SettingsRepository _settings;

  static final _day = DateFormat('d MMM y');
  static const _l = ColAlign.left;
  static const _r = ColAlign.right;

  Future<String> _shop() async {
    final s = await _settings.get(SK.shopName);
    return (s == null || s.trim().isEmpty) ? 'Akery' : s.trim();
  }

  String get _cur => Money.symbol;

  // ---------- 1. Daily sales ----------
  Future<ReportData> dailySales(DateTime day) async {
    final s = spanFor(Period.today, day);
    final sales = (await _sales.between(s.from, s.to)).reversed.toList();
    final names = {for (final c in await _customers.getAll()) c.id!: c.name};
    final gross = await _sales.grossProfit(s.from, s.to);
    final expenses = await _expenses.totalBetween(s.from, s.to);
    final cash = await _payments.totalBetween(s.from, s.to);
    final total = sales.fold<int>(0, (a, e) => a + e.totalAmount);
    final credit = sales.fold<int>(0, (a, e) => a + e.balanceDue);
    return ReportData(
      fileName: 'daily_sales',
      title: 'Daily Sales Report',
      shopName: await _shop(),
      period: _day.format(day),
      generated: DateTime.now(),
      headers: ['Time', 'Sale', 'Customer', 'Total ($_cur)', 'Paid ($_cur)', 'Owing ($_cur)'],
      aligns: [_l, _r, _l, _r, _r, _r],
      rows: [
        for (final e in sales)
          [
            DateFormat('HH:mm').format(e.date),
            '#${e.id}',
            names[e.customerId] ?? 'Walk-in',
            reportMoney(e.totalAmount),
            reportMoney(e.amountPaid),
            reportMoney(e.balanceDue),
          ]
      ],
      totals: [
        ('Number of sales', '${sales.length}'),
        ('Sales total ($_cur)', reportMoney(total)),
        ('Cash received ($_cur)', reportMoney(cash)),
        ('Credit given ($_cur)', reportMoney(credit)),
        ('Gross profit ($_cur)', reportMoney(gross)),
        ('Expenses ($_cur)', reportMoney(expenses)),
        ('Net profit ($_cur)', reportMoney(gross - expenses)),
      ],
    );
  }

  // ---------- 2. Monthly sales & profit ----------
  Future<ReportData> monthlySales(DateTime month) async {
    final s = spanFor(Period.month, month);
    final days = await _sales.dailyBreakdown(s.from, s.to);
    final total = await _sales.salesTotal(s.from, s.to);
    final gross = await _sales.grossProfit(s.from, s.to);
    final expenses = await _expenses.totalBetween(s.from, s.to);
    final cash = await _payments.totalBetween(s.from, s.to);
    final credit = await _sales.creditOutstanding(s.from, s.to);
    final count = days.fold<int>(0, (a, e) => a + e.count);
    return ReportData(
      fileName: 'monthly_sales_profit',
      title: 'Monthly Sales & Profit',
      shopName: await _shop(),
      period: DateFormat('MMMM y').format(month),
      generated: DateTime.now(),
      headers: ['Date', 'Sales', 'Sales ($_cur)', 'Profit ($_cur)'],
      aligns: [_l, _r, _r, _r],
      rows: [
        for (final d in days)
          [
            _day.format(DateTime.parse(d.day)),
            '${d.count}',
            reportMoney(d.total),
            reportMoney(d.profit),
          ]
      ],
      totals: [
        ('Number of sales', '$count'),
        ('Sales total ($_cur)', reportMoney(total)),
        ('Gross profit ($_cur)', reportMoney(gross)),
        ('Expenses ($_cur)', reportMoney(expenses)),
        ('Net profit ($_cur)', reportMoney(gross - expenses)),
        ('Cash received ($_cur)', reportMoney(cash)),
        ('Credit outstanding ($_cur)', reportMoney(credit)),
      ],
    );
  }

  // ---------- 3. Stock list ----------
  Future<ReportData> stockList() async {
    final ps = await _products.getAll();
    final units = ps.fold<int>(0, (a, p) => a + p.quantityInStock);
    final cost = ps.fold<int>(0, (a, p) => a + p.quantityInStock * p.costPrice);
    final retail = ps.fold<int>(0, (a, p) => a + p.quantityInStock * p.sellingPrice);
    return ReportData(
      fileName: 'stock_list',
      title: 'Stock List',
      shopName: await _shop(),
      period: 'As at ${DateFormat('d MMM y, HH:mm').format(DateTime.now())}',
      generated: DateTime.now(),
      headers: ['Product', 'Category', 'Qty', 'Cost ($_cur)', 'Price ($_cur)', 'Value ($_cur)'],
      aligns: [_l, _l, _r, _r, _r, _r],
      rows: [
        for (final p in ps)
          [
            _name(p.name, p.sizeOrVariant),
            p.category,
            '${p.quantityInStock}',
            reportMoney(p.costPrice),
            reportMoney(p.sellingPrice),
            reportMoney(p.quantityInStock * p.costPrice),
          ]
      ],
      totals: [
        ('Products', '${ps.length}'),
        ('Items in stock', '$units'),
        ('Stock value at cost ($_cur)', reportMoney(cost)),
        ('Stock value at selling ($_cur)', reportMoney(retail)),
      ],
    );
  }

  // ---------- 4. Low stock ----------
  Future<ReportData> lowStock() async {
    final ps = await _products.lowStock();
    return ReportData(
      fileName: 'low_stock',
      title: 'Low Stock Report',
      shopName: await _shop(),
      period: 'As at ${DateFormat('d MMM y, HH:mm').format(DateTime.now())}',
      generated: DateTime.now(),
      headers: ['Product', 'Category', 'Qty', 'Warn at'],
      aligns: [_l, _l, _r, _r],
      rows: [
        for (final p in ps)
          [
            _name(p.name, p.sizeOrVariant),
            p.category,
            '${p.quantityInStock}',
            '${p.lowStockLevel}',
          ]
      ],
      totals: [
        ('Products to reorder', '${ps.length}'),
        ('Out of stock', '${ps.where((p) => p.quantityInStock <= 0).length}'),
      ],
    );
  }

  // ---------- 5. Credit / debtors ----------
  Future<ReportData> debtors() async {
    await _sales.refreshOverdue();
    final balances = (await _customers.withBalances()).where((b) => b.totalOwing > 0).toList();
    final earliest = <int, DateTime>{};
    for (final s in await _sales.outstanding()) {
      if (s.customerId != null && s.dueDate != null) {
        final cur = earliest[s.customerId!];
        if (cur == null || s.dueDate!.isBefore(cur)) earliest[s.customerId!] = s.dueDate!;
      }
    }
    final owing = balances.fold<int>(0, (a, b) => a + b.totalOwing);
    final overdue = balances.fold<int>(0, (a, b) => a + b.overdue);
    return ReportData(
      fileName: 'debtors',
      title: 'Credit / Debtors List',
      shopName: await _shop(),
      period: 'As at ${DateFormat('d MMM y, HH:mm').format(DateTime.now())}',
      generated: DateTime.now(),
      headers: ['Customer', 'Phone', 'Owing ($_cur)', 'Overdue ($_cur)', 'Next due'],
      aligns: [_l, _l, _r, _r, _l],
      rows: [
        for (final b in balances)
          [
            b.customer.name,
            b.customer.phone ?? '-',
            reportMoney(b.totalOwing),
            reportMoney(b.overdue),
            earliest[b.customer.id] == null ? '-' : _day.format(earliest[b.customer.id]!),
          ]
      ],
      totals: [
        ('Customers owing', '${balances.length}'),
        ('Total owing ($_cur)', reportMoney(owing)),
        ('Total overdue ($_cur)', reportMoney(overdue)),
      ],
    );
  }

  // ---------- 6. Customer statement ----------
  Future<ReportData> customerStatement(Customer c) async {
    final sales = await _sales.forCustomer(c.id!);
    final payments = await _payments.forCustomer(c.id!);
    final events = <({DateTime date, String text, int debit, int credit, int order})>[
      for (final s in sales)
        (
          date: s.date,
          text: s.isOpening ? 'Opening balance (brought forward)' : 'Sale #${s.id}',
          debit: s.totalAmount,
          credit: 0,
          order: 0
        ),
      for (final p in payments)
        (
          date: p.date,
          text: 'Payment (${p.method}) for sale #${p.saleId}',
          debit: 0,
          credit: p.amount,
          order: 1
        ),
    ]..sort((a, b) {
        final byDate = a.date.compareTo(b.date);
        return byDate != 0 ? byDate : a.order.compareTo(b.order);
      });
    var balance = 0;
    final rows = <List<String>>[];
    for (final e in events) {
      balance += e.debit - e.credit;
      rows.add([
        DateFormat('d MMM y').format(e.date),
        e.text,
        e.debit == 0 ? '' : reportMoney(e.debit),
        e.credit == 0 ? '' : reportMoney(e.credit),
        reportMoney(balance),
      ]);
    }
    final bought = sales.fold<int>(0, (a, s) => a + s.totalAmount);
    final paid = payments.fold<int>(0, (a, p) => a + p.amount);
    return ReportData(
      fileName: 'statement_${c.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}',
      title: 'Customer Statement',
      shopName: await _shop(),
      period: '${c.name}${c.phone == null ? '' : ' (${c.phone})'}',
      generated: DateTime.now(),
      headers: ['Date', 'Details', 'Bought ($_cur)', 'Paid ($_cur)', 'Balance ($_cur)'],
      aligns: [_l, _l, _r, _r, _r],
      rows: rows,
      totals: [
        ('Total bought ($_cur)', reportMoney(bought)),
        ('Total paid ($_cur)', reportMoney(paid)),
        ('Balance owing ($_cur)', reportMoney(bought - paid)),
      ],
    );
  }

  // ---------- 7. Expenses ----------
  Future<ReportData> expenses(DateTime month) async {
    final s = spanFor(Period.month, month);
    final list = (await _expenses.between(s.from, s.to)).reversed.toList();
    final byCat = <String, int>{};
    for (final e in list) {
      final k = (e.category == null || e.category!.isEmpty) ? 'Other' : e.category!;
      byCat[k] = (byCat[k] ?? 0) + e.amount;
    }
    return ReportData(
      fileName: 'expenses',
      title: 'Expenses Report',
      shopName: await _shop(),
      period: DateFormat('MMMM y').format(month),
      generated: DateTime.now(),
      headers: ['Date', 'Description', 'Category', 'Amount ($_cur)'],
      aligns: [_l, _l, _l, _r],
      rows: [
        for (final e in list)
          [_day.format(e.date), e.description, e.category ?? '', reportMoney(e.amount)]
      ],
      totals: [
        for (final e in byCat.entries) ('${e.key} ($_cur)', reportMoney(e.value)),
        ('Total expenses ($_cur)', reportMoney(list.fold<int>(0, (a, e) => a + e.amount))),
      ],
    );
  }

  String _name(String name, String? variant) =>
      (variant == null || variant.isEmpty) ? name : '$name $variant';
}
