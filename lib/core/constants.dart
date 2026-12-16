/// App-wide constants. Money is ALWAYS stored as integer cents.
class T {
  static const products = 'products';
  static const customers = 'customers';
  static const sales = 'sales';
  static const saleItems = 'sale_items';
  static const payments = 'payments';
  static const stockMovements = 'stock_movements';
  static const expenses = 'expenses';
  static const remindersLog = 'reminders_log';
  static const syncQueue = 'sync_queue';
  static const settings = 'settings';
  static const users = 'users';
  static const productImages = 'product_images';
  static const suppliers = 'suppliers';
  static const supplierBills = 'supplier_bills';
  static const supplierPayments = 'supplier_payments';
}

/// owner = back office (everything). staff = front office (sell only).
enum UserRole { owner, staff }

const defaultCategories = ['Perfume', 'Foam bath', 'Roll-on', 'Clothes', 'Other'];
const paymentMethods = ['cash', 'EcoCash', 'bank', 'other'];
const defaultCreditDays = 14;
const defaultCurrencySymbol = r'$';
const defaultShopName = 'Akery';
const defaultReminderTemplate =
    'Hi {name}, this is a friendly reminder that your balance of {amount} for items bought on '
    '{date} is due on {due_date}. Thank you! – {shop_name}';

enum PaymentType { cash, credit, partial }

enum SaleStatus { paid, owing, overdue }

enum MovementType { restock, sale, adjustment, returned }

enum SyncAction { create, update, delete }

enum ReminderChannel { sms, whatsapp, email }

E? enumByName<E extends Enum>(List<E> values, String? name) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return null;
}
