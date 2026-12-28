# 0013 — Arena backtests replay the live rules in memory

- Status: Accepted
- Date: 2026-11-30

## Context

Arena backtests (STO-103) run an agent's rules over a past window, up to 24 years. The live
engine (`Arena::DailyJob#advance`, ADR 0003) already takes the simulated date everywhere. After
STO-103's first PR it also reads the universe and FX rates as of that date. But each live day costs
60–80 ms, most of it per-row writes under the round lock. Looping it would make a 24-year weekly
run take 6–10 minutes and 50,000–95,000 writes. A second, faster copy of the rules would drift
from the live one without anyone noticing.

## Decision

- **One set of rules, two ledgers and two markets.** `Arena::Rebalancer` holds the buy and sell
  plan, the hysteresis band, position sizing, fees and the price sanity checks.
  `Arena::Valuation` marks a book to market. `Arena::Calendar.step` decides what a day does:
  open, roll, rebalance or mark. Both engines call these three. They differ only in the ports
  they pass:
  - a **ledger**: `Arena::RoundLedger` writes the round's rows under its lock, and
    `Arena::Replay::Ledger` books into an unsaved `Arena::Round`;
  - a **market**: `Arena::StoredMarket` queries the bars, and `Arena::Replay::Market` serves
    them from memory.
- **The live ledger is unchanged.** `RebalanceService` and `RoundSettlementService` keep ADR 0003's
  lock and transaction. `Round#book_trade` and `#apply_settlement` are the bookkeeping. The `!`
  versions save it, and the replay keeps it unsaved, so both engines round values through the
  same column types.
- **The replay never writes.** It loads the bars a year at a time and keeps the trailing
  `RecentWindowService::DEFAULT_ROWS` per asset, or more when a user's rules need it (ADR 0020). When a round closes, the replay keeps an
  `Arena::Replay::RoundResult` and drops the round's records.
- **Parity is the guard.** `spec/services/arena/replay_service_parity_spec.rb` runs `DailyJob#advance` and
  `Arena::ReplayService` over the same fixture days. It expects identical rounds, trades and daily
  values, including FX conversion, a listing in the middle of the window, a stale holding, an
  implausible move and weekend crypto bars. A rule changed in one engine only fails it.
- **The universe rule has two readings.** One is SQL (`UniverseService::TRADEABLE_ON_SQL`), the
  other is in memory (`UniverseService.tradeable?`). The same goes for the FX rate:
  `ConverterService.rate_on` and `Replay::FxRates`. Each pair sits next to each other and the
  parity spec covers it.

## Consequences

- On the dev data, a 24-year weekly momentum run takes about 40 s and peaks near 650 MB RSS. Mean
  Reverter is the outlier: each day it recomputes a 250-row Wilder RSI for every asset, about 140 ms
  a day, so 24 years take about 20 minutes. A faster replay would need a shorter window, which
  changes the live strategy's rankings.
- Universe order and open positions are read in id order in both engines. Strategy ties and the
  cent rounding of cash per trade then come out the same.
- The bar loads bypass the query cache. A job runs under it, and it would otherwise hold every
  chunk for the whole run.
- Claude agents can't be replayed: their decisions come from the API, not from these rules
  (ADR 0005). `ReplayService` refuses them.
- Replayed rounds are built without their agent. With `inverse_of` the agent would collect them, and
  saving it would write the replay into the live tables.
- Backtests run in `Arena::BacktestJob` on a `backtests` lane with a one-thread worker process of its
  own and a Solid Queue concurrency limit of one run app-wide. A replay holds its thread for up to
  about 20 minutes, which in the bulk pool would leave imports and the daily Arena one thread. The
  extra process costs its idle memory, and a run adds about half a gigabyte while it lasts.
- A worker killed mid-run (a deploy, an OOM) leaves its run `running`: Solid Queue marks the job
  failed rather than retrying it. After `Arena::Backtest::STALLED_AFTER` such a run reads as failed
  and no longer counts as its owner's run in progress.
- A run starts three seconds after it is queued, so its result page subscribes to the finishing
  broadcast before a short replay can end.
- Every run is kept, with its trades: nothing deletes it. Its owner can give it a name (`arena_backtests.name`), which
  puts it at the top of their list. Only the owner sees the name, as a run's page opens to anyone with its link.
- Two runs are compared over the days that both cover (`Arena::SideBySide`), each counted from one stake on the first of
  them. Their own totals can't be: a run that began ten years earlier made more for that reason alone.
- Each run is drawn against buy-and-hold of its strategy's benchmark (`Arena::Benchmark::BY_CATEGORY`,
  SPY by default): the stake bought at the first day's close, no fees. Stored closes
  are adjusted for splits and dividends, so both sides include them. A run that starts before the benchmark's first price says so
  instead of drawing it.
