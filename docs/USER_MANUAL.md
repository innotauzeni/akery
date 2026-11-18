# Akery Shop – User manual

For small shops selling things like perfume, foam bath, roll-ons and clothes.
Everything works **offline**. Money is shown in your currency (default `$`, change it in Settings).

**Contents**
1. [How the app is organised](#1-how-the-app-is-organised)
2. [Create your account and log in](#2-create-your-account-and-log-in)
3. [Products and stock](#3-products-and-stock)
4. [Selling](#4-selling)
5. [Customers and credit](#5-customers-and-credit)
6. [Reminders](#6-reminders)
7. [Expenses](#7-expenses)
8. [The Home dashboard](#8-the-home-dashboard)
9. [Reports](#9-reports)
10. [Staff (assistants)](#10-staff-assistants)
11. [Settings](#11-settings)
12. [Backup, restore and CSV](#12-backup-restore-and-csv)
13. [Syncing to an accounting system (optional)](#13-syncing-to-an-accounting-system-optional)
    - [Fiscal (ZIMRA) link](#13b-fiscal-zimra--link-your-online-account)
14. [Questions and problems](#14-questions-and-problems)

---

## 1. How the app is organised

**Owner** (back office) – bottom bar: **Home · Sell · Stock · Customers · More**.
On **Home**, tap the **☰ menu** (top left) for a side menu with every area.

**Staff** (front office) – bottom bar: **Sell · More**. Staff can sell, see sales history and
record payments. They **cannot** see cost prices, change stock, add products, see reports or manage users.

> **Important – one phone per shop.** All the shop's data is stored on the phone where the app is
> installed. Staff log in **on that same phone** (log out, then the staff member logs in).
> Two phones with the app are two separate shops – they do not share data.

## 2. Create your account and log in

- First time: **Create account** – your name, **shop name**, email, password (6+ characters).
  The first account is the **owner**.
- Next time: **Log in** with the email and password.
- **Forgot your password?** It cannot be recovered. Keep it safe. (If you have a backup you can restore
  it on a fresh install – see section 12.)
- **PIN lock (optional):** **More → PIN lock** → choose a 4-digit PIN. The app then asks for the PIN when
  you open it or come back to it after a minute away. After 5 wrong tries it asks for your password.

## 3. Products and stock

### Add a product
**Stock tab → Products → Add product**

| Field | Meaning |
|---|---|
| Product name | e.g. Roll-on |
| Category | Perfume, Foam bath, Roll-on, Clothes, Other. Choose **+ New category…** to add your own |
| Size / variant | optional, e.g. 50ml, Large, Blue |
| Cost price | what you paid. Used to work out your profit |
| Selling price | what the customer pays. The app shows your profit per item |
| **How many do you have now?** | your current stock, e.g. **20** |
| Low-stock warning level | you are warned when stock falls to this number |
| Barcode | optional |

### "I have 20 Roll-ons – how do I capture them?"
Two ways:
1. When creating the product, type **20** in *How many do you have now?*
2. Or use **Stock entry** (below) – best when you receive many products at once.

### Stock entry – receive many products at once
**Stock tab → Stock entry**
1. Tap **Add product** → pick *Roll-on* → set quantity **20** (use + / − or type it) and the **cost each**.
2. Tap **Add product** again for the next product (e.g. 12 × Perfume, 30 × Foam bath).
3. Add a supplier name if you like → **Save stock**.

All lines are saved together. New products can be created right from the picker (**New product**).

### Restock one product / remove stock
Open the product (**Stock → Products → tap it**):
- **Restock** – add quantity and the cost you paid.
- **Remove** – take stock out because it is *Damaged*, a *Gift*, *Lost* or *Other* (with a reason).
- The **Stock history** lists every movement.

### Stock take (count the shelf)
**Stock tab → Stock take**
1. Count each product on the shelf and type the number in **Counted**. Leave blank to skip.
2. Tap **Review & apply** – you see how much is short or over (and its value) **before** anything changes.
3. **Apply counts** – the app corrects the stock and records the difference.

### Stock overview
The **Stock** tab shows total products, items in stock, stock value (at cost and at selling price),
low-stock and out-of-stock counts. Tap **Low stock** to see what to reorder.

## 4. Selling

**Sell tab**
1. Search or tap a category, then **tap a product** to add it. Use **+ / −** to change the quantity.
2. Tap **Checkout**.
3. Choose how the customer pays:
   - **Paid in full** – all paid now. Choose cash, EcoCash, bank or other.
   - **Part pay** – type the amount paid now; the rest becomes owing.
   - **Credit** – nothing paid now.
4. If anything is owing you **must choose a customer** (tap *Choose customer* → search, or **New customer**)
   and a **due date** (default is today + your default credit days; tap to change).
5. **Complete sale.**

The stock is reduced automatically. If you try to sell more than you have, the line turns red –
switch on **Sell anyway** only if your stock records are wrong.

### The receipt
After the sale you see the receipt. Send it with **WhatsApp**, **SMS**, **Email** or **Share**.
(SMS works without internet; WhatsApp and email need internet.) Tap **New sale** to continue.

### Sales history
On the Sell tab tap the receipt icon (top right). Tap any sale to open its receipt or record a payment.
Tags: **Paid**, **Owing**, **Overdue**.

## 5. Customers and credit

**Customers tab** – everyone you have sold to, with what they owe.
- Top cards: **Owed to you** and **Overdue** totals.
- Filters: **All · Owing · Overdue**. Search by name or phone.
- **Add customer** – name, phone (with country code, e.g. +263…), WhatsApp number (leave empty to use the
  phone), email, notes.

### One customer
Tap a customer to see their contact details, what they owe, every purchase and every payment.

- **Receive payment** – type what they paid. It is applied to their **oldest unpaid purchases first**.
- To pay one particular sale, open it (tap the purchase) → **Record payment**.
- You cannot record more than what is owed.

A purchase becomes **Overdue** automatically when its due date passes and a balance remains.

## 6. Reminders

To remind a customer: on **Home**, tap a name under **Overdue customers**; or open the customer → **Remind**.

1. The message is already written, using your template (see Settings). You can edit it.
2. Choose **SMS**, **WhatsApp** or **Email**. Your phone's app opens with the message ready – press send there.
3. Every reminder is saved under **Reminders sent** on the customer's page.

**Daily notification:** at the time you choose (default 8:00) the app tells you
"3 customers are overdue – tap to remind". Tapping it opens the overdue list.
Some phones (Xiaomi, Tecno, Infinix…) stop background apps to save battery. If the notification does not come,
set the app to **unrestricted / no battery limits** in the phone's settings.

## 7. Expenses

**More → Expenses → Add expense** – what it was for, amount, category (Transport, Rent, Airtime, Supplies, Other).
Expenses are subtracted from your profit. Delete a wrong entry with the bin icon.

## 8. The Home dashboard

Pick **Today · This week · This month**.

- **Total sales** with an arrow showing the change compared with yesterday / last week / last month.
- **Profit** = (selling price − cost) × quantity, minus your expenses. Cost is the price you paid *at the time of
  the sale*, so old sales stay correct if you change prices later.
- **Cash received** – money actually received in the period (including payments on old debts).
- **Credit given** – how much of the period's sales is still unpaid. **Owed to you** – everything owed, all time.
- **Sales, last 7 days** – tap a bar to read its value (today is gold).
- **Best sellers**, **Stock health**, **Overdue customers**, **Low stock**.
- The bell (top right) shows how many customers are overdue. The ⟳ button syncs (see section 13).
- Pull down to refresh.

## 9. Reports

**More → Reports**

| Report | Shows |
|---|---|
| Daily sales | every sale for a day, cash received, credit given, profit |
| Monthly sales & profit | day-by-day totals for a month |
| Stock list | all products, quantities, values |
| Low stock | what to reorder |
| Credit / debtors list | who owes you, overdue amounts, next due date |
| Customer statement | one customer's purchases and payments with a running balance |
| Expenses | costs for a month, by category |

Each report is shown on screen **and saved as a text file** automatically. On the report screen:
**Share** (WhatsApp, email…) and **Save as CSV** (for Excel). Past reports are in the **Saved files** tab,
where you can open, share or delete them.

An end-of-day summary is also saved automatically at about 9 pm (turn it off in Settings).
Files are inside the app; use **Share** to get them out.

## 10. Staff (assistants)

**More → Staff & access** (owner only)
- **Add staff** – name, email, password. Give them that email and password.
- **⋮ menu** – *Reset password*, or *Disable access* (and enable it again later).
- Staff log in on **your phone** and see only the selling screens. Remember to **log out** when you hand the
  phone back (More → Log out).

## 11. Settings

**More → Settings**
- **Shop name**, **owner phone**, **currency symbol**, **default credit days** (how long customers get to pay).
- **Reminder message** – edit the text. Tap `{name}` `{amount}` `{date}` `{due_date}` `{shop_name}` to insert
  them. A preview shows how it will look.
- **Daily reminder notification** – on/off and time.
- **Accounting system (sync)** – optional (section 13).
- **Daily report file** – on/off.
Press **Save settings**.

## 12. Backup, restore and CSV

Full details: **BACKUP_AND_RESTORE.md**. In short, **More → Backup & data**:
- **Back up now** – makes one file with everything and opens the share menu. Send it to yourself.
- **Restore from a backup file** – replaces the data on the phone with a backup.
- **Export all data to CSV** – spreadsheet files for Excel / Google Sheets.
- **Import products / customers (CSV)** – bring your existing lists in.
- **Get blank CSV templates** – ready-to-fill files.

## 13. Syncing to an accounting system (optional)

If you have an accounting system with an API, **Settings → Accounting system**: enter the server address and key.
The app then sends your changes whenever there is internet (when it starts, when the phone connects, every
few hours, or when you tap **Sync**). If sending fails, nothing is lost – it is kept and retried.
**More → Settings → Sync status** shows what is waiting. If you leave the address empty, nothing is ever sent.

## 13b. Fiscal (ZIMRA) – link your online account

If you fiscalise with ZIMRA through **Fiscal** (https://fiscal.daraerp.co.zw), **More → Fiscal (ZIMRA)** links Akery to your Fiscal account and sends your products there.

1. **No account yet?** Tap *Create a Fiscal account online* – register, choose a plan and pay on the website.
2. **Link:** type your Fiscal email (or username) and password (and the 6-digit code if you use an authenticator app). Your password is not stored.
3. **Prepare products:** open a product → *Tax & fiscal (optional)* → **HS code** (4, 6 or 8 digits) and **VAT %**.
4. **Check and send:** you see what will be added or updated before anything is sent. Products already on Fiscal are updated, not copied.
5. **Bring in items from Fiscal** adds products you created on the website.

Full explanation, what works today and what does not: **FISCAL_INTEGRATION.md**. Sales are not sent to ZIMRA from Akery yet.

## 14. Questions and problems

**Can two phones share the same shop data?** No. The data lives on one phone. Staff log in on that phone.

**I changed phone / my phone broke.** Restore from your backup file – see BACKUP_AND_RESTORE.md.
Without a backup file the data cannot be recovered, so back up regularly.

**A product won't delete.** Products that have already been sold cannot be deleted (it would break your records).
Set the stock to 0 instead (Remove stock, or Stock take).

**A customer won't delete.** Same – customers with sales on record are kept.

**I made a mistake on a sale.** Open the sale from Sales history. Wrong payment amounts cannot be edited;
record the correction carefully, or contact support. (Cancelling/editing sales is not in this version.)

**The notification doesn't come.** Allow notifications for the app, and set battery use to *unrestricted*.

**Amounts look wrong.** Check the currency symbol in Settings. Prices are stored exactly (in cents), so
there are no rounding errors.
