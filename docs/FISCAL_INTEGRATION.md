# Akery Shop + Fiscal (ZIMRA) – how they work together

**Akery** is the shop app on your phone. It works offline and keeps your stock, sales and credit.
**Fiscal** (https://fiscal.daraerp.co.zw, "FiscalHub") is an online service that fiscalises sales with ZIMRA
and keeps your products, stock and accounts online.

Link the two and your products can live in both places: you manage them in Akery on the counter, and see and
manage them online in Fiscal.

```
   Akery (phone, offline)                          Fiscal (online)
   ┌──────────────────────┐   products, prices,    ┌──────────────────────────┐
   │ products, stock,     │ ─────────────────────▶ │ Inventory → Items        │
   │ sales, customers     │   VAT %, HS codes      │ (and later: receipts to  │
   │                      │ ◀───────────────────── │  ZIMRA, accounting)      │
   └──────────────────────┘   new items made       └──────────────────────────┘
                              on the website
```

## What works today

| | |
|---|---|
| **Create a Fiscal account** | From the app: *More → Fiscal (ZIMRA) → Create a Fiscal account online*. It opens the Fiscal website, where you register, choose a plan and pay (EcoCash, card, bank…). |
| **Link your account** | Back in the app, sign in with your Fiscal email/username and password. Two-step codes (authenticator app) are supported. |
| **Send products to Fiscal** | Name, category, barcode, selling price, cost, VAT %, HS code, low-stock level. New items are created, existing ones are updated (never copied). You see a summary first and confirm. |
| **Opening stock (optional)** | Send your current quantities once, as opening stock. Off by default (see "Careful" below). |
| **Bring in items from Fiscal** | Items you created on the Fiscal website that Akery does not have yet are added to Akery. |
| **Unlink** | Signs the phone out of Fiscal. Nothing is deleted on either side. |

## What does NOT happen (yet)

- **Sales are not sent to ZIMRA from Akery yet.** Fiscalising each sale (fiscal receipt, QR code, fiscal day) is the next
  step. Products with an HS code and VAT % (added now) are what that step needs.
- **Stock quantities are not kept in step automatically.** Quantities are only sent once, if you choose "send my current stock".
- **Changes on Fiscal do not overwrite Akery.** Only items that Akery does not have yet are brought in.
- **Akery wins on what it sends.** If you change a price on the Fiscal website and later send again from Akery, Akery's price is put back.

## Step by step (for the shop owner)

### A. Get a Fiscal account
1. Open **More → Fiscal (ZIMRA)** (owner only).
2. Tap **Create a Fiscal account online**. On the website: register your company, choose a plan, confirm your email,
   pay the first invoice. (A free trial lets you use demo/test devices; a live ZIMRA device needs a paid plan and approval.)
3. Remember the email/username and password you chose.

### B. Link it
1. In **More → Fiscal (ZIMRA)** type your Fiscal email (or username) and password → **Link my account**.
2. If your account uses an authenticator app, type the 6-digit code.
3. You will see your company name. Your password is **not stored** on the phone – only a safe sign-in token.

> The Fiscal user must be allowed to manage stock (company administrators, operators and accountants are). If not, the
> screen says so – ask your company administrator on Fiscal.

### C. Prepare your products
For each product, open it and fill **Tax & fiscal (optional)**:
- **HS code** – ZIMRA tariff code, 4, 6 or 8 digits (normally 8).
- **VAT %** – e.g. 15, or 0 if zero-rated.
- Also give every product a **cost price** (needed if you send opening stock).

You can also add them in a CSV (`hs_code` and `tax_percent` columns) and import it.
The Fiscal screen shows how many products are still missing an HS code or VAT %.

### D. Send
1. **Check and send.** The app first does a dry run and shows: *new / updated / unchanged*, new categories, and any problems
   (for example "an HS code is 4, 6 or 8 digits"). Fix problems and try again.
2. **Send.** Done – open the Fiscal website → *Inventory* to see your items.

**Careful with "Also send my current stock".** Fiscal *adds* opening stock to whatever it already holds, and it posts
accounting entries (inventory against an offset account). Use it **once**, only if the products are not already counted on Fiscal.
The app remembers which products it has sent and never sends their opening stock twice.

### E. Bring in items from Fiscal
**Look for new items on Fiscal** lists items that exist on Fiscal but not in Akery. Confirm, and they are added
(category, prices, VAT, HS code and the stock Fiscal holds become the starting values in Akery).

## How items are matched (so nothing is duplicated)

Each product is sent with a **code**: its barcode if it has one, otherwise `AK-<number>`. Fiscal matches an item by
**code first, then by exact name**. Names are sent as "name + size" (e.g. *Roll-on 50ml*); if two products would have the
same name, `(#id)` is added so they stay separate.
If you restore Akery from a CSV on a new phone, numbers can change; matching by name keeps most items from being duplicated,
and giving products **barcodes** makes matching exact.

## Security

- Akery signs in as **you** (a Fiscal user). It never needs a device token, so no secret sits in the app.
- The password is used once. Afterwards only a **refresh token** is kept, in the phone's secure storage (not in the
  database and not in backups). Fiscal rotates it each time, and "Unlink" removes it.
- Everything goes over HTTPS to `https://fiscalapi.daraerp.co.zw`.
- After restoring a backup on a new phone, link Fiscal again (the sign-in is not part of the backup).

## For the presenter / seller

- **Selling point:** "Run your shop offline in Akery, and when you are ready to fiscalise with ZIMRA, link Fiscal – your
  products are already there." It turns Akery customers into Fiscal subscribers (and vice versa).
- **Earning from sign-ups:** Fiscal has *Refer and earn* and *Partners* (resellers). A company that registers through
  `…/app/register?ref=CODE` is attached to that code when approved, and the code's owner earns the programme's share of the
  paid subscription invoices (rules and rates are set in Fiscal by the platform operator – check them there).
  In Akery, put your code in `lib/services/fiscal_api.dart` → `FiscalConfig.referralCode`, rebuild, and the
  **Create a Fiscal account online** button carries it.
- **Honest limits to state in a demo:** sales are not fiscalised from Akery yet; one phone holds the shop's data; the
  Fiscal subscription and ZIMRA device registration are handled on the Fiscal website.
- **Demo flow (3 minutes):** More → Fiscal → show the two steps → (with a test account) link → *Check and send* → show the
  summary → send → open the Fiscal website and show the items in Inventory.

## For developers

Akery uses these Fiscal endpoints (base `https://fiscalapi.daraerp.co.zw`, JSON, camelCase):

| Purpose | Call |
|---|---|
| Sign in | `POST /api/v1/auth/login` `{identifier, password}` → `{accessToken, refreshToken, user, permissions, billingLocked, demoOnly, mfaRequired, mfaToken, mfaSetupRequired}` |
| Two-step code | `POST /api/v1/auth/login/mfa` `{mfaToken, code}` |
| Renew | `POST /api/v1/auth/refresh` `{refreshToken}` (the refresh token rotates) |
| Sign out | `POST /api/v1/auth/logout` `{refreshToken}` |
| Dry run | `POST /api/v1/inventory/import/items/check` `{rows, date, updateExisting}` |
| Send items | `POST /api/v1/inventory/import/items` (same body) |
| Read items | `GET /api/v1/inventory/items` |

Rows: `code, name, category, barcode, hsCode, sellingPrice, currency, taxPercent, cost, reorderLevel, openingQuantity`.
Permissions needed: `inventory.view` / `inventory.manage`. Inventory is **not** available to device tokens, which is why the
app signs in as a user. Errors are RFC 7807 with `errorCode` (e.g. `PAYMENT_REQUIRED` = 402).

Code: `lib/services/fiscal_api.dart` (HTTP client), `fiscal_sync.dart` (mapping, push, pull), `fiscal_manager.dart`
(the link and secure storage), `lib/screens/fiscal/fiscal_screen.dart` (UI). Tests: `test/fiscal_test.dart`,
`test/fiscal_screen_test.dart`.

### Next step: fiscalise sales from Akery
Because Akery is signed in as a Fiscal user, it can call `POST /api/v1/devices/{deviceId}/receipts` (permission
`receipts.submit`) with the sale's lines (name, HS code, quantity, price, VAT %), using `externalRef` = the Akery sale id so
retries are safe, and store the returned receipt number and QR link on the sale and its receipt. Needs: choosing the
Fiscal device, an outbox for sales made offline (sent when online; Fiscal answers `202` and queues if ZIMRA is down), and
credit notes for refunds. HS code and VAT % on every product (added now) are the prerequisite.

## Troubleshooting

**The warning says "Fiscal says your role (...) does not include keep stock".**
The app only reports what Fiscal tells it when you sign in: the roles and permissions of that Fiscal user.
"Check and send" is no longer blocked by this warning, so you can try anyway and Fiscal will answer with the exact reason.
The usual causes:

1. **The Fiscal server is an older version without the Inventory module.** Then sending ends with
   *"Fiscal answered not found for Inventory ... may be an older version"*. Ask the Fiscal administrator to update the
   server (the newer build creates the inventory permissions and gives them to the standard roles when it starts).
2. **The user's role was edited** and "keep stock" (`inventory.manage`) was unticked. On the Fiscal website:
   *Administration → Roles & access →* the user's role → tick **Keep stock: items, categories, locations...** and save,
   then in Akery sign out of Fiscal (Unlink) and link again so it reads the new permissions.
3. **A viewer role.** The *Viewer* role can see stock but not change it. Use a company administrator, operator or
   accountant account.

If the message is none of the above, it is Fiscal's own reason (for example the plan does not
include the Inventory module).

**Units.** Each product's unit (each, bottle, kg ...) is sent to Fiscal as the item's unit. Packs (cases, cartons)
are an Akery buying aid: Fiscal receives prices and stock per single item.
