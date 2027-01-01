# 0062 — A test that fell less is set beside a plain mix of its benchmark and cash that fell as much

- Status: Accepted
- Date: 2027-01-01

## Context

A test's page says "It fell less on the way", and a reader concludes that the rules were the safer choice. But anyone
falls less by putting less money in. Most of the ready-made tests made less than holding and fell less: the question is
whether the rules did better than simply holding less of the same thing.

## Decision

- **The yardstick is a mix of the test's own benchmark and cash**, over the test's own days: it holds a share of the
  benchmark and the rest in cash, goes back to that share at the close of the first session of each year, pays no
  costs, and its cash earns nothing, as the tests' cash does. If the tests' waiting money ever earns interest, the mix's
  cash earns the same.
- **The share is the one whose worst fall matches the test's** (`Arena::SameFall`). The worst fall grows with the
  share, yearly returns to it included: 20 halvings of the interval find it to a ten-thousandth of a point. Should it
  ever not grow, the fall still moves continuously with the share, so the halving still lands on a share with the same
  fall, one of several; the mix is dropped if its fall ends more than half a point from the test's. The page names the
  share and says it was picked afterwards, once the fall was known: a yardstick, not advice.
- **Only beside a test that made less than holding and fell less**, as its page shows both: "behind" by
  `LevelWithHolding`, falls rounded to the whole point. A test that made more and fell less needs no sentence; one that
  fell as much or more gets none, as matching it would take borrowed money. A test that never fell stays beside cash.
- **About the same** is `LevelWithHolding`'s half a point a year, in what one made for each dollar of the other, so
  that the page's two verdicts mean the same. A test under a year compares returns over its days, not yearly rates.
- **Worked out with the test and stored** (`same_fall_share_pct`, `same_fall_value`) by `BacktestRecordingService`
  and `StockStudyService`, from the stored benchmark and worst fall. The page draws the mix again from the share. The
  lists count from the stored amount without reading any series. Members' tests get it too.
- **`Arena::SameFall` takes a fall and a series**, not a stored test, so that other periods can reuse it.
- **Years kept for the end** (ADR 0056) never reach it: a kept test's benchmark stops where its result does, and the
  run on the kept years is a test of its own, with its own mix.
- **Tests stored before**: `Arena::SameFallJob`, queued 15 minutes after the deploy by a migration, on the `backtests`
  lane behind everyone's runs, one test at a time, finds only what is left on a second run. The weekly study's stock
  results are measured again over the days the study traded on; a result whose holding no longer matches its own waits
  for its weekly renewal. The lists say nothing until every test that fell less has its mix.
- **Where**: a sentence after the fall on the test's page, the mix as a third line of its chart, off until a button
  draws it; a column and a count on the page of tested strategies; a sentence in the buy-and-hold study's section on
  calm; `compared_with_a_mix_that_fell_as_much` and the page's sentence for assistants, in `get_backtest`,
  `run_backtest` and `compare_backtests`, over each test's own days.

## Consequences

- Results within half a point a year of the mix count as neither better nor worse, so fewer tests beat it than a strict
  comparison would say.
- The counts move with each weekly renewal, as the amounts do.
