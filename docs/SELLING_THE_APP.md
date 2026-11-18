# Selling Akery Shop – how to earn from it

These are **suggestions**, not facts about what will work. Test them with a few real shops first.

## 1. Be clear about what the app is (and is not) today

**Strengths you can sell**
- Works fully **offline** (important where data/network is unreliable or expensive).
- Tracks **stock, sales, profit, customer credit** and sends **payment reminders** (SMS/WhatsApp/email).
- **Reports as files** to share; **backup and restore** in 30 seconds; CSV import/export.
- Owner / staff roles: staff can sell without seeing costs.
- Simple, large screens made for non-technical shop owners.

**Limits to be honest about** (shops will ask – see DEMO_GUIDE.md)
- **One phone/tablet holds the shop's data.** No live sharing between phones. Staff log in on that device.
- Android only. No printer support. No editing/cancelling sales yet.
- **No in-app payment or licence system.** The app cannot lock itself or charge a subscription. Anyone who has the
  APK can use it. So revenue has to come from things around the app (below), unless you build licensing later.
- Data loss risk if the owner never backs up. Make backup training part of everything you sell.

## 2. Ways to earn (pick one to start)

| Model | How it works | Good for | Watch out |
|---|---|---|---|
| **Setup + training fee** | You visit / video-call the shop, install the app, **import their stock and customer list from CSV**, train the owner and staff, set up backups | Starting out. Easy to explain and price | Time-consuming; sell it as a package with a fixed time |
| **Support plan** (monthly/yearly) | Phone/WhatsApp help, a monthly "backup check" call, help after a phone change (restore), new-phone setup | Shops that fear losing data | You must actually answer; set support hours |
| **Sell to a group** | Market traders' association, salon/boutique groups, church/NGO women's groups, a supplier who wants their retailers to track stock | Many users from one meeting | Offer a group price and one training session |
| **Supplier / distributor bundle** | A perfume or clothing wholesaler offers the app to its retailers (they see stock discipline, fewer unpaid debts) | Bigger volume | Needs a formal agreement |
| **Custom version** (their shop name and logo, their currency, their accounting system) | You rebuild the app for a business | Larger shops / chains | Each custom build needs maintenance |
| **Accounting-system integration** | The app already sends data to an HTTP API; you connect it to their system | Businesses with an accounting system | Their API must be able to receive the data (see USER_MANUAL §13) |

**Setting a price:** work from your own numbers – the hours you spend per shop (setup, training, support), what a
shop already spends on notebooks/lost stock/bad debts, and what similar apps charge in your market. Write the price
as a clear package ("Setup + 1 hour training + 30 days support = [your price]"). Start with 3–5 shops, then adjust.

## 3. What a first customer meeting looks like

1. **Demo** (10 min, DEMO_GUIDE.md) on your phone.
2. **Their numbers:** ask how many products, how many credit customers, how many staff.
3. **Offer onboarding:** you import their stock list (they send a spreadsheet or a photo of the list – you type it
   into the CSV template, or they fill the template) and their credit customers with amounts owing.
4. **Train:** one sale, one credit sale + payment, one reminder, one **backup**, one **restore**.
5. **Leave behind:** QUICK_START.md and BACKUP_AND_RESTORE.md (print or WhatsApp), and your support number.
6. **Follow up after 3 days and after 2 weeks** – ask what's confusing; confirm they have made a backup.

## 4. Before you sell to the public – checklist

- [ ] **Release signing key** created and safely backed up (DEPLOY_APKPURE.md). Lose it and you can't update the app.
- [ ] App tested on **at least 3 different real phones** (small screen, big screen, an older Android).
- [ ] Tested on a phone with **battery saver** (notifications and the 9 pm report may be delayed).
- [ ] **Privacy policy** published at a web address (PRIVACY_POLICY.md is a template – fill in and have it reviewed).
- [ ] Store listing: name, description, 4+ screenshots (take them from the demo phone), 512×512 icon (`assets/icon.png`).
- [ ] A **support contact** (WhatsApp number / email) users can reach.
- [ ] You can answer the honest-limits questions in DEMO_GUIDE.md.
- [ ] Decided what happens when a user asks for a refund, a missing feature or lost data (write it down).
- [ ] Understand your local rules for selling software / collecting payments / registering the business.

## 5. Ideas for what to build next (based on what shops will ask for)

Ask your first customers which of these they want, and build in that order:
1. **Cancel / edit a sale** and correct mistakes.
2. **Multiple phones sharing data** (needs a server) – the biggest request you should expect from shops with staff.
3. **Receipt printing** (Bluetooth printer) and barcode scanning.
4. **Automatic cloud backup** (so owners cannot forget).
5. **Licence / subscription system** if you want to charge for the app itself.
6. **Shop logo and name on receipts.**
7. **iPhone version.**

## 6. Staying safe

- Never promise "you will never lose data" – promise "you can recover your data **if you back up**".
- Don't ask customers to send you their backup files unless they want help; those files contain their customers' data.
- Treat everything you see during support (names, phone numbers, debts) as private.
