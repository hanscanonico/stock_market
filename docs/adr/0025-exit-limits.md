# 0025 — A user's rules can sell at a loss or a gain, and wait before buying back

- Status: Accepted
- Date: 2026-12-23

## Context

A rulebook ([ADR 0020](0020-arena-rules.md)) could only sell on an indicator. The first thing people add
to a strategy is a stop-loss, and a rule can't express one: it depends on the price paid, not on the bars.

## Decision

- **Two optional limits**, `stop_loss` (1 to 90%) and `take_profit` (1 to 1,000%), in the rulebook. A
  holding is sold at the first close that far from the close it was bought at, whatever the rules say.
- **A trailing stop too**, `trailing_stop` (1 to 90%), measured from the highest close since the purchase.
  Nothing saves that peak: `Arena::Peak` reads it off the bars at each run, as ADR 0024 does for the price paid.
  A saved one would miss a close stored after its day and keep one that was corrected since, and the two engines
  would then sell on different days. A move of more than ten times, or without a trade (ADR 0015), sets no peak.
- **At the day's close, like every Arena trade** (ADR 0003). We store daily bars, and a stop filled at its
  own price inside the day would flatter the result: the price may have opened below it.
- **What a limit sold rests.** The buy rules often still hold after a stop-loss, and would buy the asset
  back the next day. It waits until they stop holding on a day it has a price. The round keeps the list
  (`resting_asset_ids`), since only the trades of the past, not today's bars, can tell.
- **A profit target or a trailing stop replaces the default exit.** Without a sell rule, a buy rule that
  stops holding sells. "Buy under an RSI of 30, sell 10% higher" would then sell as the RSI recovers, long
  before the 10%. With a target and no sell rule, only the limits sell. A trailing stop is a whole exit too,
  one that sells a gain as well as a loss. A stop-loss alone keeps the default, or a gain would never be sold.
- **The rebalancer applies them**, so both engines do (ADR 0013). Entry prices follow splits (ADR 0024), or
  a split would set off every stop-loss.
- **No alert covers a limit**: it depends on when, and at what price, the reader bought.

## Consequences

- A new round starts with nothing resting, even for an asset the last one sold at a limit.
- With a target and no stop-loss, a holding that never gains enough is never sold. The form says so.
- A halted share, whose close only repeats, isn't sold at a limit. It leaves when it goes stale (ADR 0017).
- The ready-made strategies are tested on each single asset with stop-losses and trailing stops of 5, 10 and
  20% and profit targets of 10, 20 and 50%, once a week, for the public pages `/alpha-arena/stop-loss` and
  `/alpha-arena/take-profit`. `Arena::ExitLimitStudyService` replays the test without one too: prices are
  restated between two runs, and a limit that never acts must show no change. It writes out each strategy's
  default exit as a sell rule, or a trailing stop or a target would replace it.
