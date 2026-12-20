# 0002 — Indicator snapshots as a derived projection

- Status: Accepted
- Date: 2026-07-11
- Amended: 2026-10-31 (`outbox_events` retention)

## Context

Indicator alerts and the cross-asset screener compute indicators across each
asset's price history at request/job time. The daily alert job recomputes every
alert's series independently, so two users with the same indicator on the same
asset pay for it twice, every day. This repeats work as the asset set and user
count grow.

The immutable OHLCV rows are the source of truth; indicator values are a pure
function of them. That makes indicator values a natural **derived projection** —
replaceable, rebuildable, and safe to cache — provided the projection is kept
coherent with the underlying rows.

## Decision

- **Transactional outbox** (`outbox_events`): a successful asset sync writes an
  `asset_data_updated` event. The event is durable and replayable, so a
  downstream projection is never lost to a crash between the data change and the
  reaction. `Outbox::ProcessEventsJob` drains the outbox on a schedule (and
  re-enqueues itself while a full batch remains), rebuilding snapshots per asset.
  `Maintenance::RetentionJob` deletes events 30 days after they are processed,
  so a replay can reach back 30 days at most. Unprocessed events are never
  deleted.
- **`indicator_snapshots`**: one row per (asset, date, indicator spec), where the
  spec is the (kind, period, params, output) tuple identified by a stable
  `spec_key` (see `Indicators::IndicatorSpec`). `spec_key` sidesteps nullable
  periods in the uniqueness key.
- **Spec set comes from persisted alerts only.** Screener criteria are ad-hoc
  and transient — there is nothing durable to project for them — so only the
  distinct specs referenced by active `IndicatorAlert`s (subject and compare
  series) are projected.
- **Correct by construction.** `Indicators::SnapshotProjectionService` reads
  each value through `Indicators::ConditionEvaluationService`, the module the
  alert job and the screener test conditions with. It gives every series its
  own `rows_needed` window ending at the evaluated bar, whoever asks. A snapshot
  therefore equals what the alert job sees on that bar; a spec asserts this.

## Staging: persist first, cut the read path over later

This ADR deliberately ships the **write side** — the outbox, the projection, and
verified snapshots — but does **not** yet route the alert/screener read path
through snapshots. Cutting a Pro-facing, cross-condition-capable evaluator over
to a cache is the "expand" step, and it should follow measurement, not precede
it. The projection runs nightly and on every sync, and its coverage (snapshot
count, latest date, outbox backlog) is visible on the `/admin/sync_runs`
dashboard.

**Trigger to cut over:** when the daily alert job's indicator computation is a
measured hot spot (job runtime dominated by indicator computation, or alert
volume per asset makes duplicate computation material). At that point, read the
last two snapshots per spec (latest + previous, covering both threshold and
crossing comparators) with a fall-back to on-demand computation whenever a
snapshot is missing or its date lags the asset's latest OHLCV row.
Indicators that never settle (OBV, ADL, VWAP) are the exception: yesterday's
snapshot was computed on a window one bar older than today's, so its value is
not today's "previous" and they must keep computing on demand.

## Emission is best-effort after commit, not same-transaction

The `asset_data_updated` event is written **after** the asset-sync transaction
commits, not inside it. A crash in the gap between the sync commit and the
outbox insert therefore drops that one event, and the affected asset's snapshot
stays stale until it is re-projected. This is a deliberate tradeoff, not an
atomic transactional-outbox guarantee: the emission happens outside the sync
service's own transaction so a projection concern never widens or aborts a
market-data write.

Correctness does not depend on every emission landing. The projection is a
rebuildable derived fact, and three independent paths converge it back to the
truth: the nightly re-projection reprocesses every asset, `Outbox::ProcessEventsJob`
drains any events that were written, and `rake indicators:backfill_snapshots`
rebuilds from scratch on demand. A lost event costs at most one day of staleness
for one asset, self-healing on the next run — acceptable for a cache that is
never a source of truth.

## Consequences

- The foundation and its correctness guarantee exist now; the read cutover is a
  bounded, low-risk follow-up backed by the by-construction equality spec.
- Snapshots are strictly additive today: no change to alert/screener behavior,
  so no regression risk to a working, well-tested subsystem.
- Backfill for existing alerts: `rake indicators:backfill_snapshots`.
