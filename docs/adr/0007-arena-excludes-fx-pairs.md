# 0007 — The Arena does not trade FX pairs

- Status: Accepted
- Date: 2026-10-31

## Context

The Arena converts every position to USD with `assets.currency`. Most FX pairs stored USD
there instead of their quote currency, so a position's P&L followed the pair's percentage
move. Pairs that stored their quote currency, such as `USDCNY=X`, stayed flat at about $1 a
unit.

Fixing the stored currency gives the correct USD value, which is the base currency's value:

- Every `USDxxx` pair becomes USD cash that only loses fees.
- The other pairs reduce to six exposures (EUR, GBP, AUD, NZD, CAD, CHF). A strategy scores
  `EURJPY=X` on its own chart, but P&L follows only EUR/USD.

Keeping the pair's percentage move as P&L models a margined FX trade without carry, so a
short lira position earns the lira's depreciation for free.

## Decision

`foreign_exchange` is not an Arena tradeable category, for the same reason `interest_rate`
is not: a rate is not a holding. Held pairs are sold at the next rebalance, or marked at
settlement if the round ends first. Settled rounds are not restated: the estimated P&L gap
peaks at 0.75% of starting cash and changes 2 of 68 cohort winners, both by under $30.

FX pairs remain the source of currency conversion rates.

## Consequences

- All Weather can no longer fill its book with pegged currency pairs, so its picks change.
- `assets.currency` can only be corrected on FX rows once no live round holds a pair.
  Correcting it earlier revalues open positions at a fraction of their booked value, or at
  $0 for pairs with no direct USD rate. Settlement leaves positions `open`, so check for
  this through `arena_rounds.status = 'open'`, not the position status alone.
