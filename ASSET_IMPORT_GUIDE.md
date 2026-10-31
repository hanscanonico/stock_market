# Asset Import Guide

Market data comes from Yahoo Finance via the Python scripts `asset_data.py` (full history) and `asset_data_incremental.py` (new rows since the latest date in the database). Both are normally invoked for you — by the nightly jobs or by the `data:import_asset` rake task — through the project virtualenv (`venv/bin/python`).

## Scheduled Updates (Production)

Daily updates need no setup. SolidQueue runs the recurring schedule in `config/recurring.yml`: one `DailyAssetUpdateJob` per asset category, staggered overnight (stocks at 02:00, then crypto, indexes, forex, commodities, bonds, ETFs, and interest rates through 05:30).

## Manual Import: `rails data:import_asset`

One unified task covers every scenario. Run it with no parameters to print usage.

```bash
# By company name (auto-detects symbol and mode)
COMPANY='Apple Inc.' rails data:import_asset

# By symbol (full import for new assets, incremental for existing ones)
SYMBOL=AAPL NAME='Apple Inc.' rails data:import_asset

# From a CSV file (requires SYMBOL and NAME)
CSV_FILE=aapl_data.csv SYMBOL=AAPL NAME='Apple Inc.' rails data:import_asset

# Preview without importing
DRY_RUN=true SYMBOL=AAPL NAME='Apple Inc.' rails data:import_asset
```

### Parameters

| Variable | Meaning |
|----------|---------|
| `COMPANY` | Company name; the task resolves the symbol from a built-in mapping or existing assets |
| `SYMBOL` | Yahoo Finance symbol (e.g. `AAPL`, `^GSPC`, `BTC-USD`) |
| `NAME` | Display name (defaults to the symbol) |
| `CSV_FILE` | Path to a CSV to import instead of downloading |
| `MODE` | `auto` (default), `full`, `incremental`, or `csv` |
| `CATEGORY` | One of `Asset::CATEGORIES` (`stock`, `crypto`, `index`, `foreign_exchange`, `commodity`, `interest_rate`, `bond`, `etf`); auto-detected when omitted |
| `DESCRIPTION` | Override the auto-generated description |
| `DRY_RUN` | `true` prints the planned actions without importing |

## Python Scripts (rarely run directly)

```bash
venv/bin/python asset_data.py <SYMBOL> [OUTPUT_FILE]
venv/bin/python asset_data_incremental.py <SYMBOL> [OUTPUT_FILE] [LATEST_DATE]
```

`asset_data_incremental.py` fetches from `LATEST_DATE` (YYYY-MM-DD) to today; without it, the full history. `Assets::UpdateService` passes that date from the database and deletes the temp CSV after importing.

`asset_data.py` exits 3 when Yahoo says it has no data for the symbol, or a control symbol shows Yahoo is healthy while the symbol has no timezone (final, not retried). Any other non-zero exit is treated as transient and retried. Reasons go to stderr.

## Data Structure

`Asset` is the shared record (delegated_type — see "Asset Architecture" in `CLAUDE.md`): `symbol`, `name`, `description`, `currency`, `current_price`, `last_synced_at`, etc. Each `Assets::Value` row (`asset_values` table, reached via `asset.asset_values`) holds one trading day: `date`, `open`, `high`, `low`, `close`, `volume`, `dividends`, `stock_splits`.

## Useful Queries

```ruby
asset = Asset.find_by_symbol("AAPL")
asset.latest_asset_value&.close
asset.asset_values.by_date_range(1.month.ago, Date.current)

Asset.by_type(:crypto)
```

## Notes

- Use Yahoo Finance symbol formats (`^GSPC` for S&P 500, `CAP.PA` for Euronext listings).
- Prefer incremental mode (the `auto` default picks it for existing assets) — it fetches only new rows and database constraints prevent duplicates.
- Full imports are for brand-new assets or repairing bad data.
