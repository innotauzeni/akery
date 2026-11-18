import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../data/settings_repository.dart';
import '../models/product.dart';
import '../models/stock_movement.dart';
import 'repositories.dart';

/// Bump after any stock/product write so every screen reloads.
final inventoryVersionProvider = StateProvider<int>((_) => 0);

void refreshInventory(WidgetRef ref) =>
    ref.read(inventoryVersionProvider.notifier).state++;

final productSearchProvider = StateProvider<String>((_) => '');
final productCategoryFilterProvider = StateProvider<String?>((_) => null);
final lowStockOnlyProvider = StateProvider<bool>((_) => false);

final productListProvider = FutureProvider.autoDispose<List<Product>>((ref) async {
  ref.watch(inventoryVersionProvider);
  final list = await ref.watch(productRepoProvider).getAll(
        search: ref.watch(productSearchProvider),
        category: ref.watch(productCategoryFilterProvider),
      );
  return ref.watch(lowStockOnlyProvider)
      ? list.where((p) => p.isLowStock).toList()
      : list;
});

final allProductsProvider = FutureProvider.autoDispose<List<Product>>((ref) {
  ref.watch(inventoryVersionProvider);
  return ref.watch(productRepoProvider).getAll();
});

final productProvider =
    FutureProvider.autoDispose.family<Product?, int>((ref, id) {
  ref.watch(inventoryVersionProvider);
  return ref.watch(productRepoProvider).getById(id);
});

final movementsProvider =
    FutureProvider.autoDispose.family<List<StockMovement>, int>((ref, id) {
  ref.watch(inventoryVersionProvider);
  return ref.watch(stockRepoProvider).forProduct(id);
});

final categoriesProvider = FutureProvider.autoDispose<List<String>>((ref) async {
  ref.watch(inventoryVersionProvider);
  final s = await ref.watch(settingsRepoProvider).get(SK.categories);
  if (s == null || s.trim().isEmpty) return defaultCategories;
  return s.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
});

/// Adds a category to the editable list. Returns the clean name.
Future<String> addCategory(WidgetRef ref, String name) async {
  final clean = name.replaceAll(',', ' ').trim();
  if (clean.isEmpty) return clean;
  final current = await ref.read(categoriesProvider.future);
  if (!current.any((c) => c.toLowerCase() == clean.toLowerCase())) {
    await ref
        .read(settingsRepoProvider)
        .set(SK.categories, [...current, clean].join(','));
    refreshInventory(ref);
  }
  return clean;
}

class InventorySummary {
  final int products;
  final int units;
  final int costValue; // cents
  final int retailValue; // cents
  final int lowStock;
  final int outOfStock;
  const InventorySummary(this.products, this.units, this.costValue, this.retailValue,
      this.lowStock, this.outOfStock);

  factory InventorySummary.from(List<Product> ps) => InventorySummary(
        ps.length,
        ps.fold(0, (s, p) => s + p.quantityInStock),
        ps.fold(0, (s, p) => s + p.quantityInStock * p.costPrice),
        ps.fold(0, (s, p) => s + p.quantityInStock * p.sellingPrice),
        ps.where((p) => p.isLowStock && p.quantityInStock > 0).length,
        ps.where((p) => p.quantityInStock <= 0).length,
      );
}

final inventorySummaryProvider =
    Provider.autoDispose<AsyncValue<InventorySummary>>(
        (ref) => ref.watch(allProductsProvider).whenData(InventorySummary.from));
