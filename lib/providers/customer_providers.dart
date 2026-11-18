import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/customer_repository.dart';
import '../models/customer.dart';
import '../models/payment.dart';
import '../models/reminder_log.dart';
import '../models/sale.dart';
import 'inventory_providers.dart';
import 'repositories.dart';

enum CustomerFilter { all, owing, overdue }

final customerSearchProvider = StateProvider<String>((_) => '');
final customerFilterProvider = StateProvider<CustomerFilter>((_) => CustomerFilter.all);

/// All customers with what they owe. Refreshes overdue flags first.
final allBalancesProvider = FutureProvider.autoDispose<List<CustomerBalance>>((ref) async {
  ref.watch(inventoryVersionProvider); // bumped after any sale / payment / stock write
  await ref.read(saleRepoProvider).refreshOverdue();
  return ref.read(customerRepoProvider).withBalances();
});

final filteredBalancesProvider =
    Provider.autoDispose<AsyncValue<List<CustomerBalance>>>((ref) {
  final q = ref.watch(customerSearchProvider).trim().toLowerCase();
  final f = ref.watch(customerFilterProvider);
  return ref.watch(allBalancesProvider).whenData((all) => all.where((b) {
        if (f == CustomerFilter.owing && b.totalOwing <= 0) return false;
        if (f == CustomerFilter.overdue && b.overdue <= 0) return false;
        if (q.isEmpty) return true;
        return b.customer.name.toLowerCase().contains(q) ||
            (b.customer.phone ?? '').contains(q);
      }).toList());
});

class CreditSummary {
  final int totalOwing;
  final int customersOwing;
  final int overdueAmount;
  final int overdueCustomers;
  const CreditSummary(
      this.totalOwing, this.customersOwing, this.overdueAmount, this.overdueCustomers);
}

final creditSummaryProvider = Provider.autoDispose<AsyncValue<CreditSummary>>((ref) =>
    ref.watch(allBalancesProvider).whenData((all) => CreditSummary(
          all.fold(0, (s, b) => s + b.totalOwing),
          all.where((b) => b.totalOwing > 0).length,
          all.fold(0, (s, b) => s + b.overdue),
          all.where((b) => b.overdue > 0).length,
        )));

class CustomerDetail {
  final Customer customer;
  final List<Sale> sales;
  final List<Payment> payments;
  const CustomerDetail(this.customer, this.sales, this.payments);

  int get owing => sales.fold(0, (s, e) => s + e.balanceDue);
  int get overdue => sales
      .where((s) => s.status.name == 'overdue')
      .fold(0, (s, e) => s + e.balanceDue);
  int get totalBought => sales.fold(0, (s, e) => s + e.totalAmount);
}

final customerDetailProvider =
    FutureProvider.autoDispose.family<CustomerDetail?, int>((ref, id) async {
  ref.watch(inventoryVersionProvider);
  await ref.read(saleRepoProvider).refreshOverdue();
  final c = await ref.read(customerRepoProvider).getById(id);
  if (c == null) return null;
  return CustomerDetail(
    c,
    await ref.read(saleRepoProvider).forCustomer(id),
    await ref.read(paymentRepoProvider).forCustomer(id),
  );
});

final remindersProvider =
    FutureProvider.autoDispose.family<List<ReminderLog>, int>((ref, customerId) {
  ref.watch(inventoryVersionProvider);
  return ref.read(reminderLogRepoProvider).forCustomer(customerId);
});
