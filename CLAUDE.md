# Project: Shop Tracker (Flutter, offline-first)

A mobile app for a small home business that sells perfume, foam bath, roll-ons, clothes and similar goods.
The owner needs to track stock, sales, profit and customer credit **fully offline**, send payment
reminders by SMS / WhatsApp / email, write reports to local text files, and sync to an external
accounting system when internet is available.

Build it step by step, phase by phase (see bottom). After each phase, make sure `flutter analyze`
passes and the app runs, then stop and summarise what was done.

---

## Tech stack

- Flutter (latest stable), Dart null-safety, Material 3
- State management: **Riverpod** (flutter_riverpod)
- Local database: **sqflite** (single SQLite file, all data lives here first)
- Connectivity: `connectivity_plus` (detect online/offline)
- HTTP: `http` or `dio` (sync to accounting API)
- Messaging: `url_launcher` (opens SMS app, WhatsApp `https://wa.me/<number>?text=`, `mailto:`)
- Files: `path_provider` + `dart:io` for writing text reports; `share_plus` to share report files
- Notifications: `flutter_local_notifications` (remind the owner which customers are due)
- Background: `workmanager` (daily check for overdue credit + sync attempt when online)
- Formatting: `intl` (currency + dates)

Folder structure:
```
lib/
  main.dart
  core/        (db helper, constants, currency formatter, theme)
  models/      (Product, Customer, Sale, SaleItem, Payment, StockMovement, SyncQueueItem)
  data/        (repositories – one per model, all SQL here)
  services/    (report_service, reminder_service, sync_service, notification_service)
  providers/   (Riverpod providers)
  screens/     (dashboard, products, sales, customers, credit, reports, settings)
  widgets/     (shared UI pieces)
```

---

## Data model (SQLite tables)

- **products**: id, name, category (Perfume, Foam bath, Roll-on, Clothes, Other – editable list),
  size_or_variant, cost_price, selling_price, quantity_in_stock, low_stock_level, barcode (nullable),
  created_at, updated_at
- **customers**: id, name, phone (with country code), whatsapp_number (default = phone), email,
  notes, created_at
- **sales**: id, customer_id (nullable for walk-in cash), date, total_amount, amount_paid,
  balance_due, payment_type (cash / credit / partial), due_date (for credit), status
  (paid / owing / overdue), synced (0/1)
- **sale_items**: id, sale_id, product_id, quantity, unit_price, unit_cost (copied at time of sale
  so profit stays correct if prices change later)
- **payments**: id, sale_id, customer_id, amount, date, method (cash / EcoCash / bank / other), synced
- **stock_movements**: id, product_id, type (restock / sale / adjustment / return), quantity,
  cost_price, date, note, synced
- **expenses**: id, description, amount, date, category, synced
- **reminders_log**: id, customer_id, sale_id, channel (sms / whatsapp / email), message, sent_at
- **sync_queue**: id, entity_type, entity_id, action (create/update/delete), payload_json,
  created_at, attempts, last_error

Every create/update/delete on sales, payments, stock_movements, expenses, customers and products
must also insert a row into **sync_queue** (in the same DB transaction).

---

## Features

### 1. Dashboard
- Today / this week / this month: sales total, profit, cash received, credit outstanding
- Low-stock alert list
- Customers overdue (tap → send reminder)
- Online/offline indicator + "Last synced: …" + manual Sync button

### 2. Products & stock
- Add / edit / delete products, with cost price and selling price
- Restock (adds quantity, records stock_movement with the cost)
- Stock adjustment (damaged, gift, lost) with a reason
- Search and filter by category
- Low-stock highlight

### 3. Sales (point of sale)
- Pick products (search), set quantity, auto totals
- Payment: full cash, full credit, or part payment
- If any balance is due → customer is required, ask for due date (default +14 days)
- Saving a sale reduces stock automatically; block selling more than in stock (with override option)
- Sale receipt screen with option to send receipt by WhatsApp / SMS / email

### 4. Customers & credit (who took by credit)
- Customer list with total owing per customer
- Customer detail: all purchases, payments, current balance
- Record a payment against a sale (partial payments allowed; update balance and status)
- Mark sales as **overdue** automatically when due_date has passed and balance > 0

### 5. Reminders (SMS / WhatsApp / email)
- From a customer or the overdue list, choose channel → open the app with a pre-filled message:
  "Hi {name}, this is a friendly reminder that your balance of {amount} for items bought on
  {date} is due on {due_date}. Thank you! – {shop_name}"
- Message template editable in Settings
- Works offline for SMS (opens the phone's SMS app). WhatsApp and email open when online.
- Log every reminder in reminders_log
- Daily local notification to the owner: "3 customers are overdue – tap to remind"
- Optional (later phase): automatic WhatsApp sending via an HTTP WhatsApp API (e.g. UltraMsg),
  configured in Settings with instance ID + token, only used when online

### 6. Reports – written to local text files
- Reports: Daily sales, Monthly sales & profit, Stock list, Low stock, Credit / debtors list,
  Customer statement, Expenses
- Profit = sum((unit_price − unit_cost) × qty) − expenses for the period
- Each report shown on screen AND written as a **.txt** file (also offer .csv) to:
  `getApplicationDocumentsDirectory()/reports/YYYY/MM/<report_name>_<yyyyMMdd_HHmm>.txt`
- Plain-text layout with aligned columns, header (shop name, period, generated time), totals at bottom
- Auto-write a daily summary text file at end of day (via workmanager) 
- "Share" button (share_plus) to send the file by WhatsApp / email
- Reports list screen to open or delete past report files

### 7. Sync to accounting system (when online)
- `SyncService` reads sync_queue in order, POSTs each item as JSON to the accounting API
- Base URL and API key set in Settings (store key with `flutter_secure_storage`)
- On success: delete queue row and set `synced = 1` on the record
- On failure: increment attempts, save last_error, retry later with backoff; never lose data
- Triggers: when connectivity changes to online, on app start, manual Sync button, and every few
  hours via workmanager
- Make the API layer an abstract class `AccountingApi` with one HTTP implementation, so the
  endpoint format can be changed easily. Use these default endpoints (I will adjust to my system):
  - POST /api/sync/sales, /api/sync/payments, /api/sync/stock, /api/sync/expenses,
    /api/sync/customers, /api/sync/products

### 8. Settings
- Shop name, owner phone, currency symbol (default `$`), default credit days
- Reminder message template
- Accounting API URL + key, WhatsApp API settings (optional)
- Backup: export full database file + import/restore
- Simple PIN lock on app open (optional toggle)

---

## Rules
- App must work 100% without internet; nothing should block waiting for network
- All money stored as integers in cents to avoid rounding errors; format only in the UI
- Use DB transactions for sale + items + stock + sync_queue writes
- Simple, large, friendly UI – the user is a shop owner, not technical
- Write unit tests for profit calculation, balance/payment logic and the report text formatter

---

## Build phases
1. Project setup, theme, DB helper with all tables + migrations, models, repositories
2. Products & stock screens
3. Sales / POS with credit and part-payment
4. Customers, credit tracking, record payments, overdue logic
5. Dashboard
6. Reminders (SMS / WhatsApp / email via url_launcher) + daily owner notification
7. Reports screen + text/CSV file writing + share + auto daily report
8. Sync queue + SyncService + connectivity listener + Settings
9. Backup/restore, PIN lock, tests, polish
