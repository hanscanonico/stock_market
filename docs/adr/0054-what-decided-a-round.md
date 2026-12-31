# 0054 — What decided an Arena round, from purchases that add up to its result

- Status: Accepted
- Date: 2026-12-31

## Context

A finished round's page said who won, not why. One purchase often decides a round: in December's monthly round,
Fortinet made both Claude Opus and Claude Sonnet more than their whole gain. To say so, an agent's purchases have to
add up to its result, and they didn't: settlement values what an agent still holds without booking a sale
([ADR 0003](0003-arena-execution-settlement.md)), so `arena_trades` holds only part of the money.

Revaluing those holdings later doesn't give back what settlement saw. Of the 274 rounds settled from July to
December 2026, 234 came out more than 50 cents away:

- Before 2026-11-23, a run carried the next day's date and traded at the closes of the day before
  (`Arena::PricedDay`).
- A coin's close of the run's day was still moving when the run settled the round.
- Some foreign exchange pairs were bought before their currency was stored, at a price taken as dollars.
- Dividends and corrections from the source rescale stored closes since ([ADR 0009](0009-stored-bars-follow-the-source.md)).

## Decision

- **Settlement keeps what each holding was worth**: `arena_positions.settled_usd_value`, the USD value of its mark,
  written under the round lock with the final value. A purchase's result is then the cash of its trades (purchases at
  cost, sales net of fees, cash takeovers at their deal price) plus the settled value of what is left. Splits change no
  cash, so they need nothing. The results of an agent's purchases add up to its final value less its stake, to the
  cent of each holding's rounding.
- **A purchase is everything an agent did in one asset during the round**: buying it again after a sale, adding to it
  or selling part of it all count for that one asset. Its result includes its own costs.
- **"Without its best purchase"** is the return the agent would have had if the money of its best purchase had stayed
  in cash: its final value less that purchase's result. The other trades are kept as they were. There is none when
  its best purchase lost money.
- **Costs** are the round's `fees_paid` as a share of its stake.
- **The sentence above the standings** is built from the winner's facts: one purchase decided the round when its
  best made more than its whole gain; otherwise the best purchase's share of the gain; for a winner that lost, its
  worst purchase. It adds which other agents had the same best purchase, and the round's costliest purchase.
- **Rounds settled before this change get their values once** (`Arena::SettledValuesJob`, queued by the migration
  that ships it). Each holding is valued at the price the settling run traded it at, from any trade in the same asset
  on that day, a purchase before a sale since a sale can be at a limit; otherwise at the close of the day that run
  used (`PricedDay`). It keeps the exchange rate it was bought at. The values are then scaled together to what the
  round settled at, so only their total is exact.
- **A round that the stored data puts more than 1% of its stake away keeps no values**, rather than wrong ones. Its
  agent is left out of the page's table, and the sentence is left out if it won.

## Consequences

- On 2026-12-31, against a copy of the production data: of the 274 rounds, 165 came within $1 of their settled
  value before scaling, 232 within $100 and 271 within $1,000. Three were left without values: Breakout Hunter and
  Crypto Degen in the week to 2026-07-12, and Crypto Degen in the month to 2026-07-31, all settled after the outage
  of July to September. Every other round adds up to within 25 cents, the drift of each trade's rounding of its cash.
- For a backfilled round, the split between holdings is approximate: up to 1% of the stake can sit on the wrong
  holding. Finished rounds no longer change with the stored bars, as their final value already didn't.
- A new figure about a round's purchases reads `Arena::RoundPurchases`, never the trades alone.
