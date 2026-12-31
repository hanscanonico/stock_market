# 0009 — Stored bars follow the price source

- Status: Accepted
- Date: 2026-11-06

## Context

STO-98 compared the stored price history with Yahoo and found it had drifted in
many ways. Most of it had one cause: a stored bar was never rewritten, while
Yahoo keeps revising past bars. It revises them when a session finishes, when it
corrects bad data, and after every split and dividend, which rescale every
earlier bar. The sync re-read the last 30 days but dropped every date it already
had, and fetched the full history only for an asset with no bars. So:

- splits looked like crashes (BKNG −95.8% on 2026-04-06);
- stock and ETF closes held only the dividends paid before the first import;
- the crypto, index and FX jobs stored a bar mid-session and never completed it;
- zero prices and holes from the old import code stayed forever.

Prices quoted in minor units (London pence, US cents for some futures) were
stored as if in the major currency, and currency tags were hand-written. Some
configured symbols had died, and most of the commodity list was the wrong
ticker: `SB` "Sugar" was Safe Bulkers, `CL` "Crude Oil" was Colgate-Palmolive.

## Decision

- **Finished sessions only.** `PriceSources::YahooChartRowsService#finished_sessions`
  (`asset_data.py` until STO-99 removed Python, 2026-11-21) drops a bar whose session
  is still trading, from Yahoo's `currentTradingPeriod`. The newest stored bar, and so the Arena's "today", is the
  newest finished session.
- **Re-read and rewrite.** Each sync re-reads from 30 days before the newest
  stored bar, even after an outage, and upserts what comes back.
- **A revision means a full history.** When a re-read close differs from a stored
  one by more than one unit of its fourth decimal, the sync fetches the full
  history and replaces the stored bars inside the source's date range. The newest
  stored bar is left out of that test, since its session may have been finalised
  without any adjustment. Bars older than the source's first one stay: a CSV
  backfill, or a renamed token's earlier history.
- **Stale stays stale.** An asset whose newest bar is a week old and whose re-read
  brings nothing newer is no data, so a dead symbol is not stamped synced by its
  own old bars (ADR 0001).
- **Three modes.** `history: :reread` (the nightly sync), `:full` (the one-off
  `bin/rails data:refresh_history`) and `:merge` (a CSV file, which is neither a
  full history nor filtered by date).
- **Major units, currency from the source.** `PriceSources::YahooChartRowsService`
  (`MINOR_UNITS`, `#in_major_units`) divides GBp, GBX, ZAc, ILA and USX quotes by
  100 and reports the currency; `Assets::SyncService` gives it to the asset.
- **Rows.** A zero close is rejected. A zero open, high or low is filled from the
  close, as Yahoo sometimes sends an index bar with only its close. A high or low
  that leaves out the open or the close is widened to hold them, as Yahoo's close
  for a thin future (`CT=F`, `KC=F`) or a currency pair can sit outside its range.
- **Prices under one unit** (added 2026-12-25). `Assets::PriceType` keeps four decimals from one unit up and six
  significant digits below. Four decimals everywhere hid whole days: a coin at $0.0032 can't move by less than 3%
  that way, and the site gave USTC-USD 0.00% on a day it rose 2.85%. The columns have no scale of their own. A
  revision is then more than a ten-thousandth of such a price.
- **A close from the quote** (added 2026-12-23). Yahoo can send a finished session's bar with its open, high, low
  and volume but no close, for a day or two and for every US share at once (2026-12-15 and 2026-12-22). Its last
  regular price, in the same answer, is then the close, if it is dated that session and within 2% of the day's
  range. The bar is rewritten once Yahoo completes it, like any other. An index often comes without any price that day and stays a
  session behind.
- **Quality check.** `MarketDataQualityCheckJob` (06:20 UTC) alerts on zero
  prices and closes outside the day's range (which the sync never stores, so
  those rules guard other write paths), one-day moves over 50% with no split, moves
  over 10% on a stock or fund day with one price and no volume, and gaps over 31
  days, among bars stored in the last day and dated in the last 10 days, and on
  configured symbols with no bar for 10 days (`Asset::STALE_AFTER_DAYS`). Since STO-134 it also alerts on moves
  over 8% on a split of an uneven ratio (a spin-off or a merger) or on a payout over 8% of the price, split or
  not, where the source's adjustments go wrong: replayed on the stored bars since 2015, a handful of days in
  twelve years. A bar counts as new when it is written or rewritten with other values, as when the source records
  a split a day late.
  History already stored is audited with the read-only queries in STO-98.
- **Misfiled bars** (added 2026-12-21). The source sometimes files another instrument's bars under a
  symbol, such as an older coin with the same ticker. `config/symbols/misfiled_bars.yml` lists those days and the
  sync never stores them. A holding carried across one of these jumps gained up to a million times its value in
  an Arena backtest. A symbol can list several ranges.
- **Rescaled bars** (added 2026-12-31, STO-134). The source can also keep a whole stretch of a share's history on a
  wrong scale, so that a year shows a gain nobody made (Danaher +73% in 2016, about +11% with the Fortive spin-off
  counted once). It counts a spin-off twice, as a split and as a dividend, turns a split ratio upside down, applies
  a cash payment to the shares after a reverse split instead of before, or leaves out a payout or a split in
  several. Where stored bars stop following the source, `config/symbols/rescaled_bars.yml` multiplies the prices
  (and volumes) of a range by a factor taken from a primary document: the company's Form 8937 for a US spin-off,
  the exchange ratio of a merger, the amount and ratio in a press release. Every entry cites it. The sync applies
  the factor in every mode, nightly and in `data:refresh_history`, while the source still gives the move the
  entry corrects (`jump` into `jump_on`, a ratio between two closes that later dividends don't change). Once the
  source mends its bars that move is gone and the entry stops applying, so nothing is rescaled twice. Bars on a
  scale nothing published confirms go in `misfiled_bars.yml` instead. `checked_jumps.yml` keeps the verdict on
  each day checked: corrected, real with its document, or open with what is missing. A migration applies new entries to the
  stored bars. Arena holdings are restated from the close of their purchase day (ADR 0024), so a rescale of
  earlier bars moves no open position; finished rounds and recorded trades keep their own prices; a backtest
  replayed across a corrected day gives another result than before, which is the point.
- **Successors.** `config/symbols/successors.yml` maps a symbol Yahoo stopped
  quoting to the one it quotes the same instrument under; old URLs redirect.

## Consequences

- Each split or dividend costs one full-history fetch for that asset, a few a
  night.
- Existing drift is repaired once, after deploy, by `bin/rails data:refresh_history`.
  Before running it: indicator snapshots are written but not read yet (ADR 0002),
  and the next sync rewrites the latest; alerts are stateless and only become
  truer; saved screeners may report matches the corrected bars create, once;
  the Arena ledger keeps its own trade prices, and no open position straddles a
  split.
- Retired symbols stop syncing but keep their pages. Screeners and alerts skip
  assets with no bar for 10 days, and the asset page dates the daily change by
  its session.
