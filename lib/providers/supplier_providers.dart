import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/supplier_repository.dart';
import '../models/supplier.dart';
import 'inventory_providers.dart';

final supplierRepoProvider = Provider((_) => SupplierRepository());

/// Every supplier with what you still owe them. Reloads whenever stock or money changes.
final suppliersProvider = FutureProvider.autoDispose<List<SupplierBalance>>((ref) {
  ref.watch(inventoryVersionProvider);
  return ref.read(supplierRepoProvider).withBalances();
});

final supplierBillsProvider = FutureProvider.autoDispose.family<List<SupplierBill>, int>((ref, supplierId) {
  ref.watch(inventoryVersionProvider);
  return ref.read(supplierRepoProvider).billsFor(supplierId);
});

final supplierPaymentsProvider = FutureProvider.autoDispose.family<List<SupplierPayment>, int>((ref, supplierId) {
  ref.watch(inventoryVersionProvider);
  return ref.read(supplierRepoProvider).paymentsFor(supplierId);
});
