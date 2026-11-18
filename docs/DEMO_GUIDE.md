# Demo guide – showing Akery Shop to a shop owner

Goal: in **10 minutes** the owner sees their own daily problems solved on a real phone.

## 1. Prepare the demo phone (10 minutes, once)

1. Install the app. Use a phone with a clean install (or clear the app's data).
2. **Create account** as the owner: name = *Demo*, shop name = *Demo Boutique*, email `demo@example.com`, a password you remember.
3. Load sample data fast: copy `sample-data/demo_products.csv` and `sample-data/demo_customers.csv` to the phone
   (WhatsApp them to yourself, or Google Drive / USB).
   - **More → Backup & data → Import products (CSV)** → `demo_products.csv` → Import
   - **More → Backup & data → Import customers & balances (CSV)** → `demo_customers.csv` → Import
   - You now have 12 products, 6 customers, 3 of them owing money and **one overdue** (nice for the demo).
4. Make 3–4 sales today (one cash, one credit) so **Home** has real numbers and the chart has bars.
5. Add one expense (Transport, 5.00).
6. **Back up now** and keep the file – after each demo you can **restore** it to reset the phone.
7. Charge the phone. Turn on **Do not disturb**. Check WhatsApp is installed.
8. Practise the script twice.

Bring: the demo phone, a second phone to receive the WhatsApp receipt (shows it really arrives),
a printed or digital QUICK_START.

## 2. The 10-minute script

**0:00 – Start with their problem (1 min).** Ask: *"How do you know today what stock you have, who owes you,
and how much profit you made?"* Listen. Then: *"This app does that on your phone – even without internet."*
Turn on airplane mode: *"Everything I show now works with no data."*

**1:00 – Home (1 min).** Show the dashboard: sales today vs yesterday, profit, cash received, who owes you,
best sellers, low stock. *"This is your whole shop on one screen."*

**2:00 – Add a product and stock (2 min).**
- Stock → Products → **Add product**: *Roll-on*, cost 1.50, price 3.00, **"How many do you have now?" 20**.
  *"You just type what you have."* The profit per item appears.
- Stock → **Stock entry**: add 3 products with quantities in one go. *"When your supplier delivers, you do this once."*
- (optional, 1 min) **Stock take**: type a count that differs; show *Review & apply*. *"Monthly check – the app finds what went missing."*

**4:00 – Sell (2 min).**
- Sell: tap 2 products. Checkout → **Paid in full** → Complete → show the receipt → **WhatsApp** → show the second phone receiving it.
- A **credit sale with part payment**: Checkout → **Part pay**, type an amount, choose/add a customer, show the due date. *"No more notebook for who took on credit."*

**6:00 – Customers and credit (1.5 min).** Customers tab: *Owed to you* and *Overdue*. Open the overdue customer →
**Remind** → choose SMS/WhatsApp, show the ready-written message. *"One tap to chase a debt – politely."*
Then **Receive payment**: type an amount; show the balance drop. Mention the daily "3 customers are overdue" notification.

**7:30 – Reports (1 min).** More → Reports → **Daily sales** → Share. *"Your accountant or business partner gets a file on WhatsApp."*
Show Monthly sales & profit.

**8:30 – Safety (1 min).** More → Backup & data → **Back up now**. *"If your phone breaks, install the app, tap
Restore my data, pick this file – everything is back."* This is a big trust moment; do not skip it.

**9:30 – Close (30 s).** Ask: *"Which of these would save you the most time?"* Offer to set up **their** shop right now
(import their stock list) – see SELLING_THE_APP.md.

## 3. Things to say and not say

**Say:** works offline; your data stays on your phone; you can see profit and who owes you; staff can sell without
seeing your costs; reminders by SMS/WhatsApp; reports as files you can share; backup in 30 seconds.

**Be honest about the limits (they will ask):**
| Question | Honest answer |
|---|---|
| Can my staff use it on their own phone? | Not yet. The shop's data is on **one phone/tablet**; staff log in on that device. Two phones = two separate shops. |
| Do I see my sales from my phone while I'm away? | No, data isn't shared between phones. (Optional sync sends data to an accounting system if you have one.) |
| What if I lose my phone? | Restore from your backup file on a new phone. **No backup file = no recovery.** So back up weekly. |
| Does it print receipts? | Not on a printer. It sends receipts by WhatsApp / SMS / email / share. |
| Can I edit or cancel a sale? | Not in this version. |
| Does it need internet? | No. Internet is only for sending WhatsApp/email, and the optional sync. |
| Is my data safe? | It stays on your phone. Protect it with a PIN lock and back it up. |
| iPhone? | Android only for now. |

## 4. After the demo

- Reset the demo phone: **More → Backup & data → Restore** your demo backup (takes a minute).
- Note what they asked for (new features) – ask for their WhatsApp number to follow up.
- Offer to help them start (see SELLING_THE_APP.md → onboarding).

## 5. Troubleshooting during a demo

| Problem | Fix |
|---|---|
| WhatsApp doesn't open | Customer needs a phone number with country code (+263…). Use SMS instead. |
| No overdue customer shows | Overdue comes from the imported file (one customer has a past due date). Restore your demo backup, or on a clean install import `demo_customers.csv` again. A new sale cannot have a past due date. |
| Notification not shown | Allow notifications and set battery to *unrestricted*; it is optional for the demo. |
| Forgot the password | Clear the app's data and restore your demo backup (Register screen → *Restore my data*). |
