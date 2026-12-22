# Asset Import Guide

Market data comes from Yahoo Finance through the in-app Ruby client, `PriceSources::YahooService` (ADR-0010). The nightly jobs and the `data:import_asset` rake task both fetch through it; nothing else needs installing.

## Scheduled Updates (Production)

Daily updates need no setup. SolidQueue runs the recurring schedule in `config/recurring.yml`: one `DailyAssetUpdateJob` per asset category, staggered overnight (stocks at 02:00, then crypto, indexes, forex, commodities, ETFs, and interest rates through 05:30).

## Manual Import: `rails data:import_asset`

One unified task covers every scenario. Run it with no parameters to print usage.

```bash
# By company name (auto-detects the symbol)
COMPANY='Apple Inc.' rails data:import_asset

# By symbol (the full history for a new asset, recent bars for a stored one)
SYMBOL=AAPL NAME='Apple Inc.' rails data:import_asset

# Re-read the whole history and replace the stored bars
SYMBOL=AAPL MODE=full rails data:import_asset

# From a CSV file (requires SYMBOL and NAME)
CSV_FILE=aapl_data.csv SYMBOL=AAPL NAME='Apple Inc.' rails data:import_asset

# Preview without importing
DRY_RUN=true SYMBOL=AAPL NAME='Apple Inc.' rails data:import_asset
```

### Parameters

| Variable | Meaning |
|----------|---------|
| `COMPANY` | Company name, never together with `SYMBOL` or `CSV_FILE` (the task refuses both); the task resolves the symbol from a built-in mapping, else from the one stored asset with exactly that name, ignoring case. Otherwise it imports nothing, exits 1 and lists up to 10 stored assets whose names contain the text: run it again with `SYMBOL`, taken from the list only if the company is in it |
| `SYMBOL` | Yahoo Finance symbol (e.g. `AAPL`, `^GSPC`, `BTC-USD`), in any case: the stored symbol it spells exactly, else one it matches ignoring case (the first in byte order, capitals first, if several do); a new asset is stored in capitals |
| `NAME` | Display name; renames a stored asset. Without it a stored asset keeps its name, and a new one is named after `COMPANY` or the symbol. `CSV_FILE` still requires it: give the stored name to keep it |
| `CSV_FILE` | Path to a CSV to import instead of downloading; it only adds or overwrites rows. A file that does not exist is refused |
| `MODE` | `auto` (default) re-reads recent bars, or the whole history for a new asset or one the source has revised; `full` re-reads the whole history and replaces the stored bars in its date range, and does not combine with `CSV_FILE`. Any other value is refused |
| `CATEGORY` | One of `Asset::CATEGORIES` (`stock`, `crypto`, `index`, `foreign_exchange`, `commodity`, `interest_rate`, `etf`); auto-detected when omitted. It only applies to a new asset: one other than a stored asset's own is refused, and so is an unknown one |
| `DESCRIPTION` | Replaces the description. Without it a stored asset keeps its own, and a new one gets `NAME (SYMBOL)` |
| `DRY_RUN` | `true` (or `1`) prints the planned actions without importing; it refuses what the real run refuses |

## What a Fetch Does

`Assets::SyncService` asks its price source for a symbol's daily bars: the full history for a new asset, otherwise from 30 days before the newest stored bar (ADR-0009). `PriceSources::YahooService` makes one request to Yahoo's chart endpoint (and a second, for `^GSPC`, when no bar comes back) and `PriceSources::YahooChartRowsService` turns the answer into rows.

A symbol Yahoo can prove has no data raises `PriceSources::NoDataError` (final, not retried); anything else that goes wrong raises `PriceSources::FetchError`, which the jobs retry. ADR-0010 lists which answer is which.

A `CSV_FILE` import reads the file through `PriceSources::CsvFileService` instead and only adds or overwrites rows.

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
- `auto` is enough almost always: it already fetches the whole history when the source has revised a stored bar.
- `auto` fails, exits 1 and records a failed sync for a stored asset whose newest bar is a week old or more when the source has no newer one, so a dead symbol stays stale; `MODE=full` accepts the old bars.
- `MODE=full` is for repairing one asset's bars; `bin/rails data:refresh_history` does the same for every configured asset.
- A blank variable counts as not given. Every refusal prints why, exits 1 and writes nothing.
