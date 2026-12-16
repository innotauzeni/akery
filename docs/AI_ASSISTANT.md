# Ask AI, Smart restock and the price calculator

Three helpers that turn your shop's numbers into decisions. Only **Ask AI** needs internet.

| Helper | Where | Internet | What it does |
|---|---|---|---|
| Profit & price calculator | Stock hub, side menu, product form ("Help me price this") | No | Cost each, break-even, 4 suggested prices, your own price, bundles |
| Smart restock | Stock hub, side menu | No | What to buy and how many, from your last 7/30/90 days of sales |
| Ask AI | More → Ask AI, side menu (owner only) | Yes | Free-form questions about your shop |

## The maths (so you can check it)

- **Cost each** = total paid ÷ items. 24 for 18.50 → 77.08c each (the fraction is kept; only prices shown are rounded).
- **Margin** = profit ÷ selling price. **Markup** = profit ÷ cost.
- Suggested price for a margin m: `cost ÷ (1 − m)`, rounded **up** to a shop-friendly step (5c under 2.00, 10c under 10.00, 50c under 50.00, then whole units) so rounding never eats your profit. The four cards use margins 20%, 30%, 40%, 50%.
- Example, 24 for 18.50: 30% margin → 1.15 each; selling all 24 at 1.20 gives 10.30 profit.
- **Smart restock:** sales per day = sold ÷ days. Buy enough for 30 days, minus what is on the shelf, never below the low-stock level, rounded up to whole cases for pack items. Under 7 days left = *buy now*, under 14 = *buy soon*, nothing sold in the period = *slow seller* (nothing suggested). Opening-balance rows are not sales and are ignored.

## Setting up Ask AI

1. **More → Ask AI → the sliders icon (AI settings).**
2. Choose a service and paste **your own key**:
   - **Google Gemini** – aistudio.google.com/apikey (has a free tier)
   - **OpenRouter** – openrouter.ai/keys: one key for models from many makers (this is the "route" option)
   - **OpenAI** – platform.openai.com/api-keys
   - **Anthropic Claude** – console.anthropic.com
   - **Other** – any OpenAI-compatible service (Groq, Together, DeepSeek, a local server): enter its web address
3. Tap the list icon next to **Model** to see the models your key can use, and pick one. You can also type a model name.
4. **Test connection**, then **Save**. Each service remembers its own key and model, so you can switch back and forth.

You pay the service directly. Akery has no AI account and never sees your key.

## What is sent

Each question sends: your question and this chat, plus a plain-text summary: shop name and date, sales/profit totals (today, 7 days, month), expenses this month, how many customers owe and how much, and up to 80 products (name, stock, low level, cost, price, sold in 30 days, profit from them).
**Never sent:** phone numbers, emails, notes, addresses, passwords, your key. Customer names are replaced by "Customer 1, 2…" unless you switch on *Share customer names*.
The first time, a screen shows the exact text before you agree. The key is kept in the phone's secure storage and is not in backups (enter it again after a restore).

## Limits to be honest about

- AI answers can be wrong or out of date. Treat them as advice and check the numbers.
- It only knows what is in the summary above; it cannot see receipts or customer notes.
- The provider endpoints follow each service's published format but have not been run against live accounts by the developer: if a service changes its API, use *Test connection* and the error message to see what to adjust (`lib/services/ai_client.dart`).

## For developers

`lib/core/pricing.dart`, `lib/core/restock_advisor.dart` (pure logic, unit tested), `lib/services/ai_client.dart` (Gemini, OpenAI-style, Anthropic; `http.Client` injectable), `lib/services/ai_store.dart` (settings + secure storage), `lib/services/business_snapshot.dart` (what is sent). Tests: `test/pricing_test.dart`, `test/ai_restock_test.dart`.
