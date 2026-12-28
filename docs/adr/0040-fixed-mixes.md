# 0040 — A fixed mix holds set percentages, and trades in part to go back to them

- Status: Accepted
- Date: 2026-12-28

## Context

The strategy that most people really follow is 60% stocks and 40% bonds, brought back to those numbers once a year. The
Arena couldn't test it or run it: its engine buys and sells whole holdings, in equal places. A guide of the site
answered for one pair of funds, in a table.

## Decision

- **A second kind of recipe.** `Arena::Mix` is what a user writes in place of an `Arena::Rulebook`
  ([ADR 0020](0020-arena-rules.md)): up to ten assets, each with a percentage of the money, and a schedule (every year,
  quarter or month, or never). They add up to 100 at most, and what they leave stays in cash. `Arena::Recipe` holds what
  the two share.
- **The calendar decides, not the drift.** The mix is brought back on the first day of a new period. Bands ("once stocks
  pass 65%") would be one more number to explain, for a result that hardly differs.
- **All of it on one day, or nothing.** That day is the first on which every asset has a close of its own that can be
  trusted. Selling stocks on a day when bonds can't be bought would leave the money out of both.
- **An asset that can't be traded any more leaves its part in cash**, once it is sold at its last close
  ([ADR 0017](0017-stale-holdings-exit.md)). The others keep the percentages they were given. A part without a price on
  the first day is bought as soon as it has one.
- **Sales come first**, then what they brought in is shared between the parts that fell short, after costs. An order
  under a dollar isn't made. `Arena::MixOrders` works them out, and knows nothing of prices or books.
- **One holding for each asset, bought and sold in part.** Its entry price is the average paid. Holdings follow the bars
  ([ADR 0024](0024-holdings-follow-the-bars.md)) by comparing the price paid with today's version of the same close, and
  an average is the close of no day: `restated_from` keeps the close of the last purchase, that of `entry_priced_on`.
- **A backtest shows it beside itself, never rebalanced**, at the same costs: what it became, and its worst drop from a
  high, as people rebalance for the drop more than for the gain. Rounds of a fixed length go without: each one starts
  from the percentages again. The equal split, the later starts and the record of trades are left out. They measure a
  choice among assets or the timing of whole trades, and a mix makes neither.

## Consequences

- The engine agrees with `Articles::RebalancingService`, which was written apart from it. From 2003 and from 2010 to
  2025, 60% SPY and 40% IEF give the same return a year to within 0.06 of a point. The guide rebalances at the last
  close of a year and the Arena at the first one of the next.
- Strategies that rank still never cut back a holding that grew. A rotation, which came next, does
  ([ADR 0041](0041-rotations.md)).
- An AI assistant sets a mix up as it does rules, through `run_backtest` and `create_arena_agent`.
- This isn't the page for a user's real holdings that the site once had. It is fake money, like the rest of the Arena.
