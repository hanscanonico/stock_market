# 0024 — An Arena holding follows the stored bars

- Status: Accepted
- Date: 2026-12-23

## Context

Stored bars follow the source ([ADR 0009](0009-stored-bars-follow-the-source.md)): a split or a dividend
rescales every earlier close. A live Arena position kept the shares it was bought with. After a
four-for-one split it would have shown a loss of 75%, and about thirty of the shares and funds we follow
split each year. None had yet split while an agent held it.

Dividends were already missing. The S&P 500 line counts them, being measured on stored closes, and so do
backtests.

## Decision

- **A purchase records the day of the close it was made at**, `entry_priced_on`. That can be before
  `entry_date`: on a round's first day, or while that day's bar isn't stored yet. Comparing with the close
  of `entry_date` would add a session's move to the holding.
- **A holding is restated from that close.** `Arena::HoldingsService` compares the price paid with the
  close stored for that day now, and scales the shares and the entry price so that the money spent stays
  the same. One ratio covers splits and dividends, and a close the source corrects.
- **Only a close that its neighbours confirm counts.** Another close within a week must be within about a
  quarter of it. Otherwise the bar is a bad one, such as pence for pounds, and the holding stays as bought.
  Stored splits can't tell: a Paris share's history is rescaled during the session its split takes effect,
  a day before the split itself is stored.
- **It is computed at each reading and not saved**, so it can't be applied twice and mends itself with the
  bar. The sale saves the shares sold.
- **Every reader goes through it**: rebalancing, snapshots, settlement, Claude's brief and the agent page.
- **Shares and funds only.** Coins, indexes and futures have neither splits nor dividends, and a coin's
  close still moves after a purchase made during its day.
- **Replays need nothing**, as they buy and sell on one set of bars (ADR 0013).

## Consequences

- Dividends count as if reinvested in the same share on the day, at no cost, as in the backtests.
- Holdings open on the day this ships get the newest bar stored before their purchase. For every share and
  fund held then, stored dividends explain the rest of the gap to within 0.1%.
- Dividends of positions sold before then stay missing. Finished rounds don't change.
- The holdings table can show another quantity and entry price than the purchase in the trade list. The
  page says so.
