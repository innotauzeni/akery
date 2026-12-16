# Keep your data safe – backup, restore and CSV

Your shop's data (stock, sales, customers, who owes you) is stored **only on your phone**.
If the phone is lost, broken, stolen or reset, the data goes with it – **unless you have a backup file**.
A backup takes 30 seconds. Please do it every week (every day if you sell a lot).

---

## A. Make a backup (30 seconds)

1. Open the app → **More → Backup & data**.
2. Tap **Back up now**.
3. The share menu opens. Send the file to yourself:
   - **WhatsApp** → choose your own number / "Message yourself", or
   - **Email** → send it to your own email, or
   - **Google Drive** → *Save to Drive*.
4. The file is called like `akery_backup_20261118_1430.db`.

**Tip:** Do it at the end of every week. The Home screen reminds you if you have not backed up for 7 days.
**Tip:** Keep the file somewhere that is **not only on the phone** (Drive, email, WhatsApp to yourself, a computer).

## A2. Keep the backup on the phone, in Google Drive or in OneDrive

After **Back up now** (or **Export all data to CSV**) the app asks **Where do you want to keep it?**

| Choice | What happens |
|---|---|
| **A folder on this phone** | You pick a place once (for example *Documents*). The app creates a folder with **your shop's name** inside it and saves the file there. Next time it is one tap. CSV exports go in a dated sub-folder, e.g. `CSV 20261119_1000`. |
| **Google Drive, OneDrive or another place** | The phone's *Save to...* screen opens. Choose Drive, OneDrive, a memory card or any folder, and (if you like) make a folder named after your shop. CSV files are saved as one **zip** file; unzip it to get the CSVs. |
| **Share (WhatsApp, email...)** | As before. |

Tip: do both. Keep one copy in the shop folder on the phone and one copy in Drive or OneDrive. A copy only on the phone is lost with the phone.

## B. Phone broken, lost or replaced? Get everything back

On the **new phone** (or after reinstalling the app):

1. Install the app and open it. You will see the **Create account** screen.
2. Tap **Restore my data from a backup** (at the bottom).
3. Tap **Choose file…** and pick your backup file (the `.db` file – look in Downloads, WhatsApp or Drive).
4. Wait for **Data restored**, tap **OK**.
5. **Log in with your OLD email and password.** Your products, stock, customers, sales, payments, expenses
   and staff are back. You carry on exactly where you left off.

Things **not** in the backup (enter them again): the accounting **API key**, and your **PIN** (More → PIN lock).

**Restoring on a phone that already has data?** More → Backup & data → **Restore from a backup file**.
This replaces what is on the phone. The app first saves a safety copy of the current data
(`before_restore_….db`), so a mistake can be undone.

### What if I have no backup?
Then the data cannot be recovered. That is why backups matter. Start a new account and, if you have an
old spreadsheet or a CSV export, import it (section C).

## C. CSV – spreadsheets in and out

CSV files open in **Excel** and **Google Sheets**. They are useful to:
- start quickly from a stock list you already have,
- look at your data in a spreadsheet,
- bring back **stock, prices, customers and amounts owed** if you only have CSV files.

> **Backup file vs CSV**
> The **backup file** (.db) brings back *everything*, including all sales history and payments.
> **CSV** brings back *stock, prices, customers and balances owed* – not the sales history.
> Always keep a backup file. Use CSV for spreadsheets and for starting from existing lists.

### Export everything to CSV
**More → Backup & data → Export all data to CSV** → share/save the files. You get:

| File | Contains |
|---|---|
| `products.csv` | products, prices, **current stock** (can be re-imported) |
| `customers.csv` | customers and **balance owing** (can be re-imported) |
| `sales.csv`, `sale_items.csv` | every sale and what was in it |
| `payments.csv` | every payment received |
| `expenses.csv` | your expenses |
| `stock_movements.csv` | every stock in / out |

To keep working "from where you left off" with CSV only: on the new phone create your account, then
**Import products (CSV)** with `products.csv` and **Import customers & balances (CSV)** with `customers.csv`.
Your stock, prices, customers and what each customer owes come back.

### Import your own list

1. **More → Backup & data → Get blank CSV templates** (or use the files in the `templates` folder) and open them
   in Excel / Google Sheets.
2. Fill in your rows. **Keep the first row (the headers) exactly as it is.**
3. Save as **CSV** (Excel: *File → Save As → CSV UTF-8*).
4. Get the file onto the phone (WhatsApp it to yourself, email, Google Drive, or USB).
5. **More → Backup & data → Import products (CSV)** (or *customers*) → choose the file → **Import**.
6. A summary shows how many were added, updated or skipped, and why any row was skipped.

**Products file – columns**

| Column | Required | Example |
|---|---|---|
| `name` | **yes** | Roll-on |
| `category` | no (default Other) | Roll-on |
| `size_or_variant` | no | 50ml |
| `cost_price` | no | 1.50 |
| `selling_price` | no | 3.00 |
| `quantity` | no (default 0) | 20 |
| `low_stock_level` | no (default 5) | 5 |
| `barcode` | no | 6001234567890 |
| `hs_code` | no | 33072000 (ZIMRA tariff code, 4, 6 or 8 digits) |
| `tax_percent` | no | 15 |
| `unit` | no (default each) | bottle |
| `pack_name` | no | case |
| `pack_size` | no | 12 (items in one case) |
| `pack_cost` | no | 96.00 (what one case costs; if `cost_price` is empty the cost of each item is worked out as 96.00 ÷ 12) |

Prices are normal amounts (`3.00`), **not cents**. Photos are not in CSV files; they are included in the full backup file. A product that already exists (same name and size, or same
barcode) only gets its prices/category updated – **its stock is never changed by an import**, so importing
twice does no harm.

**Customers file – columns**

| Column | Required | Example |
|---|---|---|
| `name` | **yes** | Tendai Moyo |
| `phone` | no | +263771234567 (with country code) |
| `whatsapp` | no | (empty = use phone) |
| `email` | no | tendai@example.com |
| `notes` | no | Neighbour |
| `balance_owing` | no | 25.00 |
| `due_date` | no | 2026-12-31 (year-month-day) |

If a **new** customer has a `balance_owing`, the app records it as **"Opening balance (brought forward)"**
due on `due_date` (or in your default credit days). It counts as money owed to you, and as soon as the customer pays,
you record the payment as usual. It is **not** counted as a sale or profit. Existing customers are only updated
(never given a second balance), so importing the same file twice is safe.

**Common problems**
- *"The first row must have a name column"* – the headers were changed or deleted. Use the template.
- *Accents look strange* – save as **CSV UTF-8**.
- *Skipped rows* – the message tells you the row number and what is wrong (missing name, quantity not a number…).
  Fix it in the spreadsheet and import again; rows already imported are not duplicated.

## D. A simple routine

| When | Do this |
|---|---|
| End of each day | (optional) check the automatic daily summary under Reports → Saved files |
| **End of each week** | **Back up now**, send the file to yourself |
| Once a month | Stock take; check your debtors list |
| Before changing phone | Back up, then restore on the new phone and check everything is there |
| Every few months | Practise a restore on a spare phone so you know it works |
