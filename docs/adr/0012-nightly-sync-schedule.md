# 0012 — Nightly sync schedule and the morning catch-up

- Status: Accepted; the Arena moved after the catch-up on 2026-12-22, alerts run again after it and saved
  screeners moved after it on 2026-12-24
- Date: 2026-11-21

## Context

After US clocks went back on 2026-11-01, the nightly sync stored prices one session late (STO-101).
Stocks ran at 02:00 UTC, 21:00 in New York, before Yahoo adds the closed session to its daily
history. Crypto at 02:30 UTC did not yet get the previous UTC day. Commodities at 04:00 UTC fell
inside the futures' winter regular period, which ends at 04:59 UTC, so ADR 0009's unfinished-session
rule dropped the previous day. Yahoo also publishes recent US listings, European listings and some
ETFs later: a few are still two sessions back at 05:00 UTC.

## Decision

- **Each category starts after Yahoo has its previous session, in winter and summer time**, on its own
  minute, and all finish before the first evaluation of alerts (07:00 UTC).
  A stock run takes about 2.5 minutes, the others seconds.

  | Category | UTC (was) |
  |---|---|
  | index | 03:00 (03:00) |
  | foreign_exchange | 03:30 (03:30) |
  | stock | 03:45 (02:00) |
  | crypto | 04:15 (02:30) |
  | interest_rate | 04:30 (05:30) |
  | etf | 05:00 (05:00) |
  | commodity | 05:30 (04:00) |

- **A catch-up at 10:30 UTC every day** (`CatchUpAssetUpdateJob`, lane `imports`) re-syncs only the
  configured assets whose newest bar is older than the last session they should have, as a run with
  source `catch_up` in `/admin/sync_runs`. It runs late enough for Yahoo's late publications, and
  while no US session is open.
- **"Behind" comes from the calendar alone** (`Asset.last_session_date`): yesterday UTC for crypto, the
  previous weekday for every other category, FX included since its weekend bars are sporadic. There is
  no exchange holiday calendar, so after a holiday a few assets re-sync needlessly, one request each.
  Assets with no bar for `Asset::STALE_AFTER_DAYS` are left to the nightly run: they are the dead
  symbols `MarketDataQualityCheckJob` reports.

## Consequences

- The 07:00 alerts read the previous session of the assets the nightly run brought. In three weeks of
  December 2026, the catch-up brought nearly every crypto close and one stock or ETF close in eight.
- **Alerts are evaluated again at 10:50 UTC**, for those. An alert fires once per bar, so the second run
  repeats nothing.
- **Saved screeners run at 10:55 UTC, after the catch-up** (they ran at 06:45). A screen reads only the newest
  bar, so a crossing on a late close was missed when the next close came in time. They keep one run, hence
  one email a day.
- **The Arena runs at 10:45 UTC, after the catch-up** (since 2026-12-22; it ran at 06:00). Yahoo publishes
  the previous day's crypto closes after the nightly run, so the 06:00 run traded crypto a day late.
- **The Arena's health check, at 11:15, runs the day again when an active agent has no value for it.** The run
  takes about five minutes in working hours, when deploys happen. Solid Queue starts no recurring task that came
  due while the app was down. A run cut short goes back to the queue if its worker stops cleanly, but is marked
  failed and not retried if it is killed first. Running a day twice is safe: decisions, trades and daily values
  are unique per day.
- **The Arena's day is the last one over on which an asset it can trade has a close**
  (`Arena::UniverseService.newest_price_date`). Some currency pairs carry weekend dates, so the newest close
  of any asset dated Friday's trades Saturday and Sunday. And the catch-up already brings that day's close for
  indexes in Asia: with today as the day, stocks would miss the session before.
- `MarketDataFreshnessCheckJob` counts only `schedule` runs for its missing and failing alerts, so a
  catch-up run neither hides a missing nightly run nor skews the failure shares; its stalled alert
  covers every run.
- `PriceSources::YahooComparisonService` paused during both import windows, until STO-99 removed it with
  yfinance on 2026-11-21.
