import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/calc.dart';
import '../core/date_range.dart';
import '../data/sale_repository.dart';
import '../data/settings_repository.dart';
import '../models/expense.dart';
import 'inventory_providers.dart';
import 'repositories.dart';

final dashboardPeriodProvider = StateProvider<Period>((_) => Period.today);

class PeriodStats {
  final int sales; // total sold
  final int grossProfit; // sum((price - cost) * qty)
  final int expenses;
  final int cashReceived; // payments taken in the period
  final int credit; // still unpaid on sales made in the period
  const PeriodStats(this.sales, this.grossProfit, this.expenses, this.cashReceived, this.credit);

  /// Profit = gross profit − expenses.
  int get netProfit => Calc.netProfit(grossProfit: grossProfit, expenses: expenses);
}

Future<PeriodStats> _statsFor(Ref ref, DateSpan s) async {
  final sales = ref.read(saleRepoProvider);
  return PeriodStats(
    await sales.salesTotal(s.from, s.to),
    await sales.grossProfit(s.from, s.to),
    await ref.read(expenseRepoProvider).totalBetween(s.from, s.to),
    await ref.read(paymentRepoProvider).totalBetween(s.from, s.to),
    await sales.creditOutstanding(s.from, s.to),
  );
}

final periodStatsProvider =
    FutureProvider.autoDispose.family<PeriodStats, Period>((ref, period) {
  ref.watch(inventoryVersionProvider);
  return _statsFor(ref, spanFor(period, DateTime.now()));
});

/// The same numbers for yesterday / last week / last month (for the trend arrow).
final previousStatsProvider =
    FutureProvider.autoDispose.family<PeriodStats, Period>((ref, period) {
  ref.watch(inventoryVersionProvider);
  return _statsFor(ref, previousSpanFor(period, DateTime.now()));
});

/// One bar per day for the last 7 days (days with no sales are zero).
class DayBar {
  final DateTime day;
  final int total;
  const DayBar(this.day, this.total);
}

final last7DaysProvider = FutureProvider.autoDispose<List<DayBar>>((ref) async {
  ref.watch(inventoryVersionProvider);
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, now.day - 6);
  final end = DateTime(now.year, now.month, now.day + 1);
  final stats = await ref.read(saleRepoProvider).dailyBreakdown(start, end);
  final byDay = {for (final s in stats) s.day: s.total};
  return [
    for (var i = 0; i < 7; i++)
      () {
        final d = DateTime(start.year, start.month, start.day + i);
        final key = '${d.year.toString().padLeft(4, '0')}-'
            '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        return DayBar(d, byDay[key] ?? 0);
      }()
  ];
});

final topProductsProvider =
    FutureProvider.autoDispose.family<List<TopProduct>, Period>((ref, period) {
  ref.watch(inventoryVersionProvider);
  final s = spanFor(period, DateTime.now());
  return ref.read(saleRepoProvider).topProducts(s.from, s.to);
});

/// Connectivity only says a network is connected (not that the internet works).
bool _online(List<ConnectivityResult> r) => r.any((e) => e != ConnectivityResult.none);

final onlineProvider = StreamProvider.autoDispose<bool>((ref) async* {
  final c = Connectivity();
  yield _online(await c.checkConnectivity());
  yield* c.onConnectivityChanged.map(_online);
});

final lastSyncedProvider = FutureProvider.autoDispose<DateTime?>((ref) async {
  ref.watch(inventoryVersionProvider);
  final v = await ref.read(settingsRepoProvider).get(SK.lastSynced);
  return v == null ? null : DateTime.tryParse(v);
});

/// Changes waiting to be sent to the accounting system.
final pendingSyncProvider = FutureProvider.autoDispose<int>((ref) {
  ref.watch(inventoryVersionProvider);
  return ref.read(syncQueueRepoProvider).count();
});

/// Expenses of the current month.
final monthExpensesProvider = FutureProvider.autoDispose<List<Expense>>((ref) {
  ref.watch(inventoryVersionProvider);
  final s = spanFor(Period.month, DateTime.now());
  return ref.read(expenseRepoProvider).between(s.from, s.to);
});
