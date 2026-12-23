# 0024 — An Arena holding follows the stored bars

- Status: Accepted
- Date: 2026-12-23

## Context

Stored bars follow the source ([ADR 0009](0009-stored-bars-follow-the-source.md)): a split or a dividend
rescales every earlier close, and a wrong close is corrected later. A live Arena position kept the shares
it was bought with. After a four-for-one split it would have shown a loss of 75%, and about thirty of the
shares and funds we follow split each year. None had yet split while an agent held it.

Dividends were already missing. The S&P 500 line counts them, being measured on stored closes, and so do
backtests. The open one-year rounds had missed 0.35% on average that way, and up to 1.1%.

Of 242 shares and funds held on 2026-12-21, ten had a purchase price that neither a split nor a dividend
explained: Paris closes the source had corrected since, by up to 3%. The agent kept a gain nobody made.

## Decision

- **A holding is restated from its purchase day's close.** `Arena::HoldingsService` compares the price
  paid with the close stored for that day now, and scales the shares and the entry price so that the money
  spent stays the same. One ratio covers splits, dividends and corrections, and needs no list of events.
- **It is computed at each reading and not saved**, so it can't be applied twice and a bad bar mends
  itself with the bar. The sale saves the shares sold.
- **Every reader goes through it**: rebalancing, snapshots, settlement, Claude's brief and the agent page.
- **Shares and funds only.** Coins, indexes and futures have neither splits nor dividends, and coins were
  mostly bought at the previous day's close until 2026-12-22.
- **Replays need nothing**, as they buy and sell on one set of bars (ADR 0013).

## Consequences

- Dividends count as if reinvested in the same share on the day, at no cost, as in the backtests.
- Open rounds move once, on the day this ships, by -0.6 to +0.8 points. Finished rounds don't change.
- The holdings table can show another quantity and entry price than the purchase in the trade list.
- Purchases before 2026-11-23 were made at the close of the session before their date (ADR 0019), so that
  is the close they are compared with.
