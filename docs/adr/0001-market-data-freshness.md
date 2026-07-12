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
  `arena`, `imports`, `maintenance`, plus a `default` safety net. Three worker
  pools: a dedicated `critical` pool that neither imports, notifications, nor the
  heavy daily Arena orchestration can ever occupy, a separate `notifications`
  pool, and a bounded `imports,maintenance,default,arena` pool. The heavy daily
  Arena run rides the last pool so it cannot monopolize the single critical
  thread. Each pool is its own forked process with its own DB connection pool, so
  lane thread counts don't pressure Puma's primary pool.
- **Retries for transient imports** (`AssetSyncJob` concern): retry
  `PythonScriptRunnerService::Error` with backoff, up to 3 attempts, surfacing a
  failure to the operator only once retries are exhausted.
- **Per-asset concurrency guard**: SolidQueue `limits_concurrency` keyed by
  symbol, shared across the scheduled update and the manual import, so the same
  asset is never imported twice at once. Duration exceeds the 300s full-import
  timeout so the semaphore can't expire mid-import.
- **Durable sync runs** (`asset_sync_runs` / `asset_sync_attempts`): a bulk sync
  opens a run sized to the batch; each asset folds its terminal outcome
  (success, or failure with error class/message and attempt count) back in, and
  the run completes when all assets report. Freshness surfaced on an admin
  dashboard at `/admin/sync_runs`, including runs that stalled (never reported).

## Consequences

- The morning Arena and alert jobs no longer queue behind the overnight import
  fan-out.
- Transient failures self-heal; only durable failures page a human.
- Operators can see, per run, what synced, what failed and why, and what is
  going stale — the "why" and "will it retry" the old flow could not answer.
- Cost: one extra forked worker process (~one Rails process of RAM) on the 1GB
  machine, tunable via `JOB_CONCURRENCY` / `IMPORT_CONCURRENCY`.
