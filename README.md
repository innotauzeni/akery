# Akery Shop

An offline-first Android app for small shops: stock, sales, profit and customer credit, with payment reminders,
reports, backup and an optional link to a Fiscal (ZIMRA) account. Built with Flutter.

Everything is stored on the phone first (SQLite), so the app never waits for a network.

## Features

- **Sell**: cash, credit or part payment; stock updates automatically; receipts by WhatsApp, SMS or email
- **Stock**: products, stock entry (many lines at once), stock take, low-stock alerts
- **Customers & credit**: balances, part payments, overdue marking, one-tap reminders, daily overdue notification
- **Dashboard**: sales, profit, cash and credit for today / week / month, 7-day chart, best sellers
- **Reports**: daily, monthly, stock, low stock, debtors, customer statements, expenses (text and CSV, shareable)
- **Safety**: full backup and restore, CSV import and export, optional PIN lock, owner and staff logins
- **Optional integrations**: sync to an accounting API; link a Fiscal (ZIMRA) account and send products to it

## Tech

Flutter (Material 3), Riverpod, sqflite, workmanager, flutter_local_notifications, url_launcher, share_plus.
Money is stored as integer cents.

## Run

```
flutter pub get
flutter run
flutter test
```

## Build a small release APK

Create your own signing key and `android/key.properties` (never commit them), then:

```
flutter build apk --release --target-platform android-arm,android-arm64 --obfuscate --split-debug-info=build/symbols
```

Details are in [DEPLOY_APKPURE.md](DEPLOY_APKPURE.md).

## Documentation

User manual, quick start, backup guide, demo script and the Fiscal integration guide are in [docs/](docs/).
The store listing text and images are in [store-listing/apkpure/](store-listing/apkpure/).
The project plan is in [CLAUDE.md](CLAUDE.md).

## Not in this repository

Signing keys, `key.properties`, built APKs and crash symbols are deliberately ignored (see `.gitignore`).
