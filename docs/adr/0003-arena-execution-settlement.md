# 0003 — Arena execution and settlement semantics

- Status: Accepted
- Date: 2026-07-11

## Context

An Arena rebalance moves a round's basket toward its strategy's picks: it closes
positions that fell out of tolerance and opens refill buys, booking a trade for
each. Originally, closing a position and booking its trade happened in separate
transactions:

```
position.update!(status: "closed", ...)   # transaction A
record_trade!(...)                          # transaction B (opens its own)
```

A failure between A and B left a position closed but its cash-crediting trade
unbooked — the round's cash silently wrong. Worse, the rebalance is "naturally
idempotent per (round, date)": a retry sees the position already closed and does
**not** re-sell it, so the lost cash never reappears. The buy path had the same
open-then-book gap.

## Decision

- **One atomic, locked unit per rebalance.** `RebalanceService#call` runs the
  whole basket move — every position close, its trade, each refill buy, and the
  snapshot — inside `round.with_lock { ... }`. The row lock serializes any
  concurrent rebalance of the same round; the surrounding transaction makes the
  move all-or-nothing. Every service called under the lock reads from the local
  DB (scoring, execution prices, FX rates as of the trade date), so no external I/O is held.
  Claude agents keep this by deciding in a pre-pass; see ADR 0005.
- **Atomic settlement.** `RoundSettlementService` wraps `settle!` and its closing
  snapshot in `round.with_lock`, so a crash can't leave a settled round without
  its final equity point.
- **Idempotency at the database.** A unique index on
  `arena_trades (arena_round_id, asset_id, side, executed_on)` encodes the
  invariant that a round trades a given asset at most once per side per day. A
  retry or double-dispatch that tried to re-book the same logical trade fails
  loudly instead of silently doubling a position or cash movement.

## Consequences

- The partial-apply window is closed: a mid-rebalance failure rolls the whole
  move back, and the next run recomputes cleanly from a consistent state
  (verified by a regression spec).
- `Arena::DailyJob` already isolates and reports per-agent failures, so an
  atomic rollback surfaces as a skipped agent for that day, not a corrupted book.
- `Round#record_trade!` keeps its own inner transaction for standalone use; under
  the rebalance lock it simply joins the outer transaction.
