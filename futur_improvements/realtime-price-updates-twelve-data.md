# Plan: Real-Time Intraday Price Updates via Twelve Data

## Context

Currently asset prices (`current_price`, `daily_change_percent`) are refreshed only once per day via the nightly `DailyAssetUpdateJob` chain. That job runs full OHLCV history downloads through yfinance/Python. Users see stale prices all day.

The goal is to add a separate intraday price-polling layer using the **Twelve Data API** ($29/mo Basic plan) that refreshes `current_price` and `daily_change_percent` every ~20 minutes during trading hours, then pushes those updates to any open browser via Turbo Streams/ActionCable — no page reload needed.

**Why Twelve Data**: 766 symbols across 8 categories (stocks, ETFs, indices, forex, crypto, commodities). Finnhub's free tier (60 calls/min) would take 13+ minutes per full sweep; Polygon.io is US-focused and misses many categories. Twelve Data's batch `/price` endpoint handles multiple symbols per request (1 credit/symbol), giving 55,000 credits/day = ~71 full sweeps = one sweep every ~20 minutes. Coverage matches every asset category in this app.

**Daily yfinance jobs stay unchanged** — they're still correct for full OHLCV history and `AssetValue` records. Only the `current_price` / `daily_change_percent` cache switches to Twelve Data.

---

## Architecture Overview

```
recurring.yml (intraday cron, per category)
  → IntradayPriceUpdateJob(category)
      → Assets::CurrentPriceRefreshService.call(category:)
          → Twelve Data REST API: GET /price?symbol=A,B,C,...&apikey=...
          → Asset.where(symbol: returned_symbols)
              .each { update_columns(current_price:, daily_change_percent:, last_price_refreshed_at:) }
          → Turbo::StreamsChannel.broadcast_replace_to("asset_prices", target: "asset_price_#{id}", ...)
              → browser replaces #asset_price_<id> in any subscribed view
```

---

## Implementation Steps

### 1. Twelve Data API credential

Add to Rails credentials:
```yaml
# config/credentials.yml.enc (dev) and credentials/production.yml.enc (prod)
twelve_data:
  api_key: "YOUR_KEY"
```

Access via `Rails.application.credentials.twelve_data[:api_key]`.

### 2. Migration: add `last_price_refreshed_at` to assets

```ruby
add_column :assets, :last_price_refreshed_at, :datetime
add_index :assets, :last_price_refreshed_at
```

Separates "price last polled intraday" from `last_synced_at` (full history sync). Lets the UI show data freshness.

### 3. New service: `Assets::CurrentPriceRefreshService`

Location: `app/services/assets/current_price_refresh_service.rb`

- `self.call(category:)` entry point (matches existing `include Callable` pattern)
- Fetches all `Asset` records for the category that have been synced at least once (`last_synced_at.present?`)
- Calls Twelve Data batch price endpoint:
  ```
  GET https://api.twelvedata.com/price?symbol=AAPL,MSFT,...&apikey=KEY
  ```
  Twelve Data maps each symbol to `{"price": "185.23"}` or `{"code": 400, "message": "..."}` for failures.
- For each asset with a valid returned price:
  - Computes `daily_change_percent` using `previous_close` from a second batch call to `/eod?symbol=...` — OR uses the existing `AssetValue` latest row to avoid an extra API call: `((price - prev_close) / prev_close * 100).round(2)`.
  - Calls `asset.update_columns(current_price:, daily_change_percent:, last_price_refreshed_at: Time.current)` — skips callbacks, never touches `AssetValue`.
  - Broadcasts Turbo Stream replace to channel `"asset_prices"`, target `"asset_price_#{asset.id}"`, partial `"assets/asset_price"`.
- Handles HTTP errors gracefully (logs + skips assets with API errors; does not raise).
- Uses `Net::HTTP` — no new gem required.

**Twelve Data symbol format notes**:
- US stocks: plain symbol (`AAPL`)
- International stocks: `SYMBOL:EXCHANGE` (e.g. `MC:EPA` for LVMH) — Twelve Data uses a different format than yfinance's Yahoo tickers. **This mapping needs to be verified per symbol.** For the initial implementation, US-listed symbols work as-is; international symbols may need a translation layer.
- Crypto: `BTC/USD`
- Forex: `EUR/USD`
- Commodities/indices: varies — Twelve Data has its own ticker format

**Practical approach for symbol mapping**: Start with assets that already exist in the DB (`Asset.where(last_synced_at: ..)`). For symbols that return a 400 from Twelve Data, log and skip — this surfaces which symbols need format translation, without breaking the whole batch.

### 4. New job: `IntradayPriceUpdateJob`

Location: `app/jobs/intraday_price_update_job.rb`

```ruby
class IntradayPriceUpdateJob < ApplicationJob
  queue_as :default

  def perform(category)
    Assets::CurrentPriceRefreshService.call(category: category)
  end
end
```

Single batch call per category (unlike `DailyAssetUpdateJob`'s per-asset fan-out — batching is essential to stay within Twelve Data credit limits).

### 5. New recurring.yml entries

Add under `production:` with market-hours cron windows (UTC):

```yaml
intraday_price_stock:
  class: IntradayPriceUpdateJob
  args: ["stock"]
  schedule: "*/20 14-21 * * 1-5"     # every 20 min, Mon-Fri US market hours

intraday_price_etf:
  class: IntradayPriceUpdateJob
  args: ["etf"]
  schedule: "*/20 14-21 * * 1-5"

intraday_price_index:
  class: IntradayPriceUpdateJob
  args: ["index"]
  schedule: "*/20 8-21 * * 1-5"      # wider window covers EU + US indices

intraday_price_crypto:
  class: IntradayPriceUpdateJob
  args: ["crypto"]
  schedule: "*/15 * * * *"            # every 15 min, 24/7

intraday_price_foreign_exchange:
  class: IntradayPriceUpdateJob
  args: ["foreign_exchange"]
  schedule: "*/20 8-17 * * 1-5"

intraday_price_commodity:
  class: IntradayPriceUpdateJob
  args: ["commodity"]
  schedule: "0 * * * 1-5"            # hourly on weekdays
```

`bond` and `interest_rate` omitted — those don't have meaningful intraday price changes.

**Credit budget check**:
- Stock (578 symbols): 3/hr × ~7 hrs × 578 = ~12,138 credits/day
- ETF (57): 3/hr × ~7 hrs × 57 = 1,197 credits/day
- Index (32): 3/hr × ~13 hrs × 32 = 1,248 credits/day
- Crypto (35): 4/hr × 24 hrs × 35 = 3,360 credits/day
- FX (37): 3/hr × ~9 hrs × 37 = 999 credits/day
- Commodity (19): 1/hr × ~9 hrs × 19 = 171 credits/day
- **Total ≈ 19,113 credits/day** — comfortably within the 55,000/day Basic plan limit

### 6. New partial: `app/views/assets/_asset_price.html.erb`

Shared Turbo Stream broadcast target rendering price + change:

```erb
<span id="asset_price_<%= asset.id %>">
  <% if asset.current_price %>
    <%= format_asset_price(asset.current_price, asset.currency) %>
  <% end %>
  <% if asset.daily_change_percent %>
    <% change = asset.daily_change_percent %>
    <span class="<%= change >= 0 ? 'positive' : 'negative' %>">
      <%= change >= 0 ? '▲' : '▼' %> <%= change >= 0 ? '+' : '' %><%= change %>%
    </span>
  <% end %>
</span>
```

### 7. View updates

**`app/views/assets/show.html.erb`** — price hero (lines 69-80):
- Wrap the price `<div class="asset-price">` and delta `<div class="asset-delta">` in `<span id="asset_price_<%= @show.asset.id %>">...</span>`
- Add `<%= turbo_stream_from "asset_prices" %>` near the top

**`app/views/assets/_asset_row.html.erb`** — instruments list rows:
- Wrap the content of the price `<td>` and change `<td>` with `render "assets/asset_price", asset: asset`

**`app/views/watchlists/show.html.erb`**:
- Add `<%= turbo_stream_from "asset_prices" %>` at top
- Same `render "assets/asset_price", asset: asset` in price+change cells

**`app/views/assets/index.html.erb`** (if it renders `_asset_row`):
- Add `<%= turbo_stream_from "asset_prices" %>`

**`app/views/screeners/_results.html.erb`**:
- Wrap price cell with `<span id="asset_price_<%= match[:asset].id %>">` and use `format_asset_price` helper

---

## Files to Create

| File | Purpose |
|------|---------|
| `db/migrate/TIMESTAMP_add_last_price_refreshed_at_to_assets.rb` | New column |
| `app/services/assets/current_price_refresh_service.rb` | Twelve Data batch fetch + Turbo broadcast |
| `app/jobs/intraday_price_update_job.rb` | Job wrapper |
| `app/views/assets/_asset_price.html.erb` | Shared price+change partial (Turbo target) |

## Files to Modify

| File | Change |
|------|--------|
| `config/credentials.yml.enc` | Add `twelve_data.api_key` |
| `config/credentials/production.yml.enc` | Same for production |
| `config/recurring.yml` | Add 6 intraday schedules |
| `app/views/assets/show.html.erb` | Add `turbo_stream_from`, wrap price hero with ID |
| `app/views/assets/_asset_row.html.erb` | Use `_asset_price` partial for price+change cells |
| `app/views/watchlists/show.html.erb` | Add `turbo_stream_from`, use `_asset_price` partial |
| `app/views/assets/index.html.erb` | Add `turbo_stream_from` |
| `app/views/screeners/_results.html.erb` | Wrap price with ID |

## Key Reuse

- `Turbo::StreamsChannel.broadcast_replace_to` pattern from `app/jobs/single_asset_update_job.rb:20`
- `include Callable` concern for `self.call` entry point
- `format_asset_price` helper already used in existing price views

---

## Known Risk: Symbol Format Translation

Twelve Data uses different ticker formats than yfinance (e.g., `MC:EPA` vs `MC.PA`). For the ~578 international stocks this may require a symbol mapping layer. **Recommended approach**: ship without mapping first — log Twelve Data 400 errors to identify which symbols need translation, then add a `twelve_data_symbol` column or a mapping hash in a follow-up. US stocks, crypto, and forex will work immediately.

---

## Verification

1. `bundle exec rails db:migrate` — confirm `last_price_refreshed_at` column exists
2. Add Twelve Data API key to credentials (`rails credentials:edit`)
3. Rails console: `Assets::CurrentPriceRefreshService.call(category: "crypto")` — verify prices update in DB and Turbo broadcasts fire (check logs for `Turbo::StreamsChannel broadcast`)
4. Open watchlist or asset show page in browser, trigger service in console — confirm price updates without page reload
5. `bundle exec rspec` — no regressions
6. Write system spec for `IntradayPriceUpdateJob`: job runs → `current_price` updates → broadcast fires
