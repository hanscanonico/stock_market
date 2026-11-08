# 0001 — Market-data sync: lanes, retries, and durable runs

- Status: Accepted
- Date: 2026-07-11

## Context

Market data is pulled per asset through Python scripts that can hold a worker
thread for up to 300 seconds (full history) or 120 seconds (incremental). The
original design ran every job — imports, Arena settlement, Stripe webhooks,
alert mail, housekeeping — through a single default queue on three shared
threads, with no retry for transient failures and no durable record of a sync
beyond `assets.last_synced_at`. Three consequences followed:

1. A nightly import fan-out (hundreds of jobs) could delay time-sensitive money
   and settlement work sharing the same threads.
2. A single transient network error skipped an asset until the next day's cron —
   `ApplicationJob` retried only `ActiveRecord::Deadlocked`.
3. There was no operational answer to "did last night's sync finish, which
   assets are stale, and why?"

## Decision

- **Named job lanes** (`config/queue.yml`): `critical`, `notifications`,
  `arena`, `imports`, `maintenance`, plus a `default` safety net. Two worker
  pools, sized for the 1GB box: a dedicated `critical` pool that neither imports,
  notifications, nor the heavy daily Arena orchestration can ever occupy, and a
  bounded bulk `notifications,imports,maintenance,default,arena` pool that carries
  every other lane. The heavy jobs (indicator alert evaluation, the import
  fan-out, the row-locked daily Arena run) share the bulk pool with each other but
  can never monopolize the single critical thread. Holding at two forked processes
  (each with its own DB connection pool) bounds memory and Postgres connections on
  the single unmanaged node.
- **Retries for transient imports** (`AssetSyncJob` concern): retry
  `PriceSources::FetchError` with backoff, up to 3 attempts, surfacing a failure to
  the operator only once retries are exhausted. `PriceSources::NoDataError` is final,
  not transient: one failed attempt with the reason, no retry, no Sentry event, and
  no fresh `last_synced_at`, so the asset shows as stale. It still counts toward the
  run's `failed_count`, so the 20% freshness alert catches a mass misclassification.
- **Per-asset concurrency guard**: SolidQueue `limits_concurrency` keyed by
  symbol, shared across the scheduled update and the manual import, so the same
  asset is never imported twice at once. Duration exceeds the 300s full-import
  timeout so the semaphore can't expire mid-import.
- **Durable sync runs** (`asset_sync_runs` / `asset_sync_attempts`): a bulk sync
  opens a run sized to the batch; each asset folds its terminal outcome
  (success, or failure with error class/message and attempt count) back in, and
  the run completes when all assets report. Freshness surfaced on an admin
  dashboard at `/admin/sync_runs`, including runs that stalled (never reported).

### Telling "no data" from an outage

For the symbols the `yahoo_ruby_client` feature covers, ADR 0010's error table replaces this section.

An empty result proves nothing: by default yfinance turns an outage into an empty
frame. `asset_data.py` asks it to raise and exits 3 (no data) only on proof, checked
on 1.7.0, the version `requirements.txt` pins for the image, and on 0.2.65:

| yfinance raises | Seen on | Outcome |
|---|---|---|
| `YFPricesMissingError`, Yahoo said "No data found" | dead symbol, timezone cached | no data |
| `YFPricesMissingError`, no Yahoo text | symbol known, no prices in the window | no data if `^GSPC` is healthy, else retry |
| `YFTzMissingError` | dead symbol; also a Yahoo 5xx on 1.7.0 | no data if `^GSPC` is healthy, else retry |
| `YFPricesMissingError`, other Yahoo text or status | Yahoo 5xx | retry |
| any other exception, or an empty frame | outage, rate limit | retry |

`Assets::SyncService` applies the same rule to any source: no rows at all is a fetch
failure, while rows that all fail validation are no data.

Known gap: a failure that hits only this symbol while `^GSPC` is healthy reads as no
data for that run, and heals on the next sync.

## Consequences

- The morning Arena and alert jobs no longer queue behind the overnight import
  fan-out.
- Transient failures self-heal; only durable failures page a human.
- Operators can see, per run, what synced, what failed and why, and what is
  going stale — the "why" and "will it retry" the old flow could not answer.
- A lane no worker serves is caught by `QueueLagWatchdogJob` (critical lane,
  every 15 minutes), which alerts when a ready job waits past its lane threshold
  (added after the July–September 2026 bulk-lane outage went unnoticed).
- `MarketDataFreshnessCheckJob` (maintenance lane, hourly) alerts on stalled
  runs, categories with no completed scheduled run in 26 hours, and scheduled
  runs that completed with more than 20% of their assets failed.
- Cost: one extra forked worker process (~one Rails process of RAM) on the 1GB
  machine, tunable via `JOB_CONCURRENCY` / `IMPORT_CONCURRENCY`.
