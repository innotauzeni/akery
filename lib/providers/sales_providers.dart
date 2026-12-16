import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../data/settings_repository.dart';
import '../models/customer.dart';
import '../models/payment.dart';
import '../models/product.dart';
import '../models/sale.dart';
import '../services/messaging_service.dart';
import '../services/receipt_service.dart';
import 'inventory_providers.dart';
import 'repositories.dart';

class CartLine {
  final Product product;
  final int qty;
  const CartLine(this.product, this.qty);
  int get total => product.sellingPrice * qty;
}

/// The sale being built at the till.
class CartNotifier extends StateNotifier<List<CartLine>> {
  CartNotifier() : super(const []);

  int qtyOf(int productId) {
    for (final l in state) {
      if (l.product.id == productId) return l.qty;
    }
    return 0;
  }

  void add(Product p) => setQty(p, qtyOf(p.id!) + 1);

  void setQty(Product p, int qty) {
    final rest = state.where((l) => l.product.id != p.id).toList();
    if (qty <= 0) {
      state = rest;
      return;
    }
    // keep the original position in the list
    final idx = state.indexWhere((l) => l.product.id == p.id);
    final line = CartLine(p, qty);
    if (idx < 0) {
      state = [...rest, line];
    } else {
      state = [...state]..[idx] = line;
    }
  }

  void remove(Product p) => setQty(p, 0);
  void clear() => state = const [];
}

final cartProvider =
    StateNotifierProvider<CartNotifier, List<CartLine>>((_) => CartNotifier());

final cartTotalProvider =
    Provider<int>((ref) => ref.watch(cartProvider).fold(0, (s, l) => s + l.total));

final cartCountProvider =
    Provider<int>((ref) => ref.watch(cartProvider).fold(0, (s, l) => s + l.qty));

final messagingProvider = Provider((_) => MessagingService());

/// Everything the receipt screen needs.
class ReceiptData {
  final Sale sale;
  final List<ReceiptLine> lines;
  final Customer? customer;
  final String shopName;
  final List<Payment> payments;
  const ReceiptData(this.sale, this.lines, this.customer, this.shopName, this.payments);

  String get text => ReceiptService.buildText(
        shopName: shopName,
        saleId: sale.id!,
        date: sale.date,
        customerName: customer?.name,
        lines: lines,
        total: sale.totalAmount,
        paid: sale.amountPaid,
        balance: sale.balanceDue,
        dueDate: sale.dueDate,
      );
}

final receiptProvider =
    FutureProvider.autoDispose.family<ReceiptData, int>((ref, saleId) async {
  ref.watch(inventoryVersionProvider); // reload after payments
  final sales = ref.read(saleRepoProvider);
  final sale = await sales.getById(saleId);
  if (sale == null) throw 'This sale was cancelled.';
  final items = await sales.itemsFor(saleId);
  final products = ref.read(productRepoProvider);
  final lines = <ReceiptLine>[];
  for (final it in items) {
    final p = await products.getById(it.productId);
    final name = p == null
        ? 'Item'
        : (p.sizeOrVariant == null || p.sizeOrVariant!.isEmpty
            ? p.name
            : '${p.name} ${p.sizeOrVariant}');
    lines.add(ReceiptLine(name, it.quantity, it.unitPrice));
  }
  if (lines.isEmpty && sale.isOpening) {
    lines.add(ReceiptLine('Opening balance (brought forward)', 1, sale.totalAmount));
  }
  final customer = sale.customerId == null
      ? null
      : await ref.read(customerRepoProvider).getById(sale.customerId!);
  final shop = await ref.read(settingsRepoProvider).get(SK.shopName);
  final payments = await ref.read(paymentRepoProvider).forSale(saleId);
  return ReceiptData(sale, lines, customer,
      (shop == null || shop.isEmpty) ? defaultShopName : shop, payments);
});

class SaleSummary {
  final Sale sale;
  final String? customerName;
  const SaleSummary(this.sale, this.customerName);
}

final salesHistoryProvider = FutureProvider.autoDispose<List<SaleSummary>>((ref) async {
  ref.watch(inventoryVersionProvider); // reload after new sales
  await ref.read(saleRepoProvider).refreshOverdue();
  final sales = await ref.read(saleRepoProvider).recent();
  final customers = {
    for (final c in await ref.read(customerRepoProvider).getAll()) c.id!: c.name
  };
  return [for (final s in sales) SaleSummary(s, customers[s.customerId])];
});
