# APKPure listing – copy and paste

Everything below is ready to paste into the APKPure developer console
(https://developer.apkpure.com). Items in **[square brackets]** are yours to fill in.

> **Check against APKPure's form.** I could not find APKPure's own written limits, so the sizes and text lengths below
> follow the stricter, common store limits (Google Play style): title 30, short description 80, icon 512×512 PNG,
> feature graphic 1024×500, 2–8 phone screenshots. If APKPure's form shows a different limit, adjust.
> The listing is for **version 1.0.0 (build 1)**, package **`com.akery.shop_tracker`**.

---

## 1. Files to upload

All in `store-listing/apkpure/`:

| Field | File | Size |
|---|---|---|
| **App icon** | `icon_512.png` | 512 × 512 PNG |
| **Feature graphic / banner** | `feature_graphic_1024x500.png` | 1024 × 500 PNG |
| **Screenshot 1** | `screenshots/01_dashboard_your_whole_shop.png` | 1080 × 1920 |
| **Screenshot 2** | `screenshots/02_sell_in_seconds.png` | 1080 × 1920 |
| **Screenshot 3** | `screenshots/03_receipts_on_whatsapp.png` | 1080 × 1920 |
| **Screenshot 4** | `screenshots/04_customer_credit.png` | 1080 × 1920 |
| **Screenshot 5** | `screenshots/05_stock_control.png` | 1080 × 1920 |
| **Screenshot 6** | `screenshots/06_reports.png` | 1080 × 1920 |
| **Screenshot 7** | `screenshots/07_works_offline_safe_backup.png` | 1080 × 1920 |
| **The app** | `build/app/outputs/flutter-apk/app-release.apk` (**rebuild, signed with your own key** – see below) | |

The screenshots are the app's real screens, rendered with demo data ("Demo Boutique"), placed in a phone frame with a
headline. Keep them in this order – the first two are what people see before they tap.

To remake them after changing the app:
```
flutter test tool/store_screenshots/capture_test.dart
powershell -ExecutionPolicy Bypass -File tool/store_screenshots/compose.ps1
```

---

## 2. App name (max 30 characters)

```
Akery Shop - Stock & Sales
```

## 3. Short description (max 80 characters)

```
Offline stock, sales, profit & credit tracker for shops. Receipts on WhatsApp.
```

## 4. Full description

```
Akery Shop is a simple, fast app for small shops, boutiques and home businesses. Track your stock, record sales, see your profit and keep control of customers who buy on credit - all on your phone, and all without internet.

Made for businesses that sell perfume, foam bath, roll-ons, clothes and similar goods.

SELL IN SECONDS
- Tap products to build a sale
- Cash, credit or part payment
- Stock goes down automatically
- Send the receipt by WhatsApp, SMS or email

KNOW YOUR STOCK
- Add products with cost and selling price and see your profit on each item
- Receive many products at once with Stock entry
- Count the shelf with Stock take and fix any difference
- Low-stock and out-of-stock warnings

TRACK CUSTOMER CREDIT
- See who owes you and how much
- Part payments and due dates
- Overdue customers are flagged automatically
- One-tap payment reminders by SMS, WhatsApp or email, using your own message
- A daily notification such as "3 customers are overdue"

SEE HOW YOU ARE DOING
- Dashboard for today, this week and this month: sales, profit, cash received and credit given
- Compare with yesterday, last week or last month
- Best sellers, stock health and a 7-day sales chart

REPORTS YOU CAN SHARE
- Daily sales, monthly profit, stock list, low stock, debtors, customer statements and expenses
- Saved as text files, with CSV for Excel or Google Sheets
- An automatic end-of-day summary

WORKS OFFLINE. KEEPS YOUR DATA SAFE.
- Everything is stored on your phone first, so the app never waits for a network
- Back up to a single file and restore it on a new phone
- Bring in your product and customer lists from a spreadsheet (CSV)
- Optional PIN lock

PRICE IT RIGHT, BUY THE RIGHT STOCK
- Profit and price calculator: bought 24 for 18.50? See your cost each, your profit and prices to charge, including bundle deals
- Buy in cases and packs: the cost of each item is worked out for you
- Suppliers: record stock bought on credit, see what you owe and who is overdue, and pay them off
- Smart restock: what to buy and how many, from your own sales
- Optional AI helper: ask questions about your shop using your own Gemini, OpenRouter, OpenAI or Claude key

FOR GROWING SHOPS
- Owner and staff logins: staff can sell without seeing your costs
- Expenses, so your profit is accurate
- Optional sync to an accounting system that you control
- Optional link to a Fiscal (ZIMRA) online account, to send your products there

YOUR DATA, YOUR PHONE
No ads. No tracking. Your business data stays on your phone unless you choose to share or sync it.

GOOD TO KNOW
- The shop's data lives on one phone or tablet. Staff log in on that same device.
- Make a backup regularly: if a phone is lost and there is no backup, the data cannot be recovered.

Questions or ideas? support@daraerp.co.zw or WhatsApp +263 77 491 4150
```

*(Length: 2,313 characters – well inside a 4,000 limit. It uses plain "-" bullets because some store forms
drop special characters.)*

## 5. What's new (release notes for 1.0.0)

```
First release of Akery Shop:
- Stock, sales, profit and customer credit - fully offline
- Receipts and payment reminders by WhatsApp, SMS and email
- Dashboard, reports (text and CSV), backup and restore
- Owner and staff logins, optional PIN lock
```

## 6. Classification

| Field | Value |
|---|---|
| **Category** | Business *(second choice: Productivity)* |
| **Content rating / age** | Everyone (no violence, no mature content, no user-to-user chat, no location, no purchases inside the app) |
| **Language** | English |
| **Price** | **[Free / your choice]** – the app has no payment system inside it |
| **Contains ads?** | No |
| **In-app purchases?** | No |
| **Developer / publisher name** | **Innocent Tauzeni** |
| **Contact email** | **support@daraerp.co.zw** |
| **Website** | **https://daraerp.co.zw** |
| **Privacy policy URL** | **[web address where you publish `docs/PRIVACY_POLICY.md`]** – required |

**Search keywords / tags** (use what fits the form's limit):
`inventory, stock, point of sale, POS, sales tracker, shop, small business, receipts, customer credit, debtors, profit, bookkeeping, offline`

## 7. Permissions the app asks for (be ready to explain)

From the release build's merged manifest:

| Permission | Why |
|---|---|
| `INTERNET`, `ACCESS_NETWORK_STATE` | Only for the optional accounting/Fiscal sync, and to show Online/Offline. The app works fully without them. |
| `POST_NOTIFICATIONS` | The daily "customers are overdue" reminder. |
| `RECEIVE_BOOT_COMPLETED`, `WAKE_LOCK`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_SHORT_SERVICE` | Added by the background-work library so the daily reminder, the evening report file and the optional sync still run after the phone restarts. |
| `VIBRATE` | Notification vibration. |

The app does **not** request contacts, location, camera, microphone, SMS-sending or storage permissions.
Messages to customers are sent by opening the phone's own SMS / WhatsApp / email app; the user presses send there.

## 8. Data safety answers (if the form asks)

- **Data collected by the developer:** None. Business data is stored on the user's device only.
- **Data shared with third parties:** None by the app. The user may share files (backups, reports, receipts) with apps they choose, and may turn on sync to a server they control. If the owner turns on the optional AI helper with their own key, their question and a short shop summary (no phone numbers or emails) go to the AI service they chose, only when they ask a question. Declare this if the form asks about sharing data with third parties.
- **Data encrypted in transit:** Yes (HTTPS) for the optional sync and Fiscal link.
- **Can users delete their data?** Yes – clear the app's storage or uninstall.
- **Account creation:** A local account on the phone (no server account).

## 9. Before you press Publish – checklist

- [ ] **Release signing key.** The APK from the last build is signed with the *debug* key. Create your key and
      `android/key.properties` as in `DEPLOY_APKPURE.md`, then run `flutter build apk --release`. **Back up the key file and
      passwords** – without them you cannot publish updates.
- [ ] Optional: put your Fiscal referral/partner code in `lib/services/fiscal_api.dart` (`FiscalConfig.referralCode`) *before* that build.
- [ ] Install the signed APK on a real phone and make a sale, a credit sale + payment, a backup and a restore.
- [ ] Privacy policy published at a web address and pasted above.
- [ ] Support email / WhatsApp filled in (section 4 and 6).
- [ ] Icon, banner and screenshots uploaded in the order above.
- [ ] Version shown on the store matches the APK: **1.0.0 (1)**. Every later upload needs a higher build number
      (`version: 1.0.1+2` in `pubspec.yaml`).

## 10. Honest notes

- The screenshots use demo data and are renders of the real screens, not photos of a phone.
- The listing says staff log in on the same device and that sales are not fiscalised from the app. Keep those statements:
  they stop users from expecting something the app does not do yet.
- If you add features later (multi-phone sync, receipt printing, fiscalising sales), update the description and screenshots.
