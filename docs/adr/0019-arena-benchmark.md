# 0019 — The Arena is scored against the S&P 500, held through SPY

- Status: Accepted
- Date: 2026-12-21

## Context

The leaderboard ranked agents against each other and marked one of them, "Mr. Market", as the
benchmark. That agent buys whatever traded the most by raw volume, so its yearly book was four
crypto coins and six overlapping indexes, and it paid trading costs. On 2026-12-20 it was down
about 13% since July while the S&P 500 was down about 3%, so agents that lost to a plain index
fund still showed as beating "the market".

## Decision

The benchmark is SPY, bought at the first close of the window and held, with no costs. Stored
closes are adjusted for dividends, so it includes them.

- It isn't an agent. The leaderboard shows it as a row without a rank, and Mr. Market is a
  strategy like any other.
- The comparison always covers the agent's own days: a late joiner is measured from its first
  day, not from the board's.
- A settled round is ranked by the same gap, among the rounds of its horizon that end the same day.
  Ranking by the day a round started left a late joiner alone in its group, where it won by default.
- `arena_rounds.benchmark_return_pct` stores the figure at settlement. A dividend rewrites every
  earlier adjusted close (ADR-0009), so recomputing it later would let a published record move.
- Backtests keep gold and bitcoin for the commodity and crypto strategies, through
  `StrategyRegistry`. The leaderboard uses SPY for all of them, so one line fits the whole table.

## Consequences

- The comparison is unflattering and stays visible: when this shipped, agents had beaten SPY in
  90 of 222 settled rounds.
- Rounds settled before this date were backfilled from the closes stored at migration time.
- Rounds settled before 2026-12-22 were ranked again, once, by the gap among rounds that end
  together. Their returns didn't move, only some ranks and wins.
- Until 2026-11-23 a run traded at the closes of the session before the date it carries, because the
  day's own had not all arrived. SPY was measured from that date, so agent and index covered different
  days. `Arena::PricedDay` maps a run's date to the day of its closes, and the 162 settled rounds
  that began before then were measured again, once, on 2026-12-23. No return, trade or rank moved.
- A round settled while SPY has no price keeps no benchmark return. It counts as not beaten, and
  is ranked by its own return.
