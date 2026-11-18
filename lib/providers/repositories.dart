import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/customer_repository.dart';
import '../data/expense_repository.dart';
import '../data/payment_repository.dart';
import '../data/product_repository.dart';
import '../data/reminder_log_repository.dart';
import '../data/sale_repository.dart';
import '../data/settings_repository.dart';
import '../data/stock_movement_repository.dart';
import '../data/sync_queue_repository.dart';

final productRepoProvider = Provider((_) => ProductRepository());
final customerRepoProvider = Provider((_) => CustomerRepository());
final saleRepoProvider = Provider((_) => SaleRepository());
final paymentRepoProvider = Provider((_) => PaymentRepository());
final stockRepoProvider = Provider((_) => StockMovementRepository());
final expenseRepoProvider = Provider((_) => ExpenseRepository());
final reminderLogRepoProvider = Provider((_) => ReminderLogRepository());
final syncQueueRepoProvider = Provider((_) => SyncQueueRepository());
final settingsRepoProvider = Provider((_) => SettingsRepository());
