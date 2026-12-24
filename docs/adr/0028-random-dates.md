# 0028 — A test on one asset is compared with its own trades on random dates

- Status: Accepted
- Date: 2026-12-24

## Context

A strategy that ends far above its stake may owe it to the asset, which rose, or to a few lucky days. The pages
said so in words. The comparison with holding doesn't settle it: a strategy in cash two days in three earns less
than the asset even when it picks its days well.

## Decision

- **Keep the trades, change their dates.** `Arena::RandomDatesService` puts the holdings of a finished run in a
  random order, at random places in the window, 1,000 times. The number of trades, the length of each and the days
  in the market stay the same, so only the choice of days differs. Shuffling the asset's daily moves instead would
  also break its trends, and flatter the rules that follow them.
- **Costs cancel out.** A trade pays a share of what it moves, the same on any date. The run's final value, scaled
  by the gap between the two gains, is what the random dates would have left. No price is read again: for a run on
  one asset, the stored benchmark is that asset (ADR 0019).
- **One asset only, five closed trades at least.** On a list, the rules also choose what to buy, and random dates
  can't say what they would have bought.
- **Stored with the run**, drawn from the seed of its id: the page never changes between two visits.
- **95% is called rare, and never proof.** One test in twenty gets there by chance, and the site shows hundreds.

## Consequences

- A result near the limit can move to the other side when the test is renewed.
- A test that is always invested leaves no day to move its trades to, and gets no comparison.
