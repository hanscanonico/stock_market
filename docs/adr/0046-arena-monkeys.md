# 0046 — Every Arena result is set against 1,000 random monkeys

- Status: Accepted
- Date: 2026-12-31

## Context

The Random Monkey agent is one draw of luck, and a costly one: it picks again every day, so it pays far more in
trading costs than the agents it stands beside. "Ahead of the Random Monkey" said little, and "Claude beat it in 3 of
11 rounds" looked like a verdict. One run of anything is a single throw of the dice.

## Decision

- **1,000 monkeys per group of rounds.** Rounds of one horizon that start and end on the same days meet the same
  monkeys. Each monkey buys five assets (`StrategyRegistry::TOP_N`'s default, and the Claude agents' number) drawn at
  random from `Arena::UniverseService` on the first day. That list is everything the Arena trades, without the
  companies that are gone but still quoted, and without assets whose record was made after the first day: one added
  later arrives with years of history, often because it had done well, so drawing it would buy with hindsight. It
  also keeps an open band from drawing again when assets are added. Renamed symbols keep their record, so none drops
  out that way.
- **Always five, whatever an agent holds.** Every agent of a group meets the same monkeys, so that one figure ranks
  them all and a round's place can't be bettered by holding more or fewer. Five is what most agents hold. Against an
  agent with two picks, the monkeys spread their risk more than it does; against one with ten, less. A place says
  how far a result is from luck at that spread, not at the agent's own. The monkey buys them in equal parts at `Arena::FeeSchedule`'s cost and
  holds them. Nothing is charged at the end, as at settlement. A late joiner's round starts on another day, so it
  meets monkeys of its own.
- **Seeded by the group:** horizon, first and last day. Each run draws the same monkeys again.
- **The closes the rounds traded at.** A day is valued at the closes of `Arena::PricedDay`, through
  `Arena::Quotes` over bars read once (`Arena::MonkeyPrices`): the same close, USD rate and takeover price as a
  position, carried over days without one. On 2026-12-31 every finished group's S&P 500 return over
  those dates matched its stored `benchmark_return_pct`.
- **Kept, not the monkeys.** `arena_monkey_bands` keeps the 5%, 50% and 95% lines of each day a round was valued.
  `arena_rounds.monkeys_beaten` keeps how many of the 1,000 each round beat at its newest value. A monkey level with a
  round, to four decimals of a percent, doesn't count as beaten.
- **After the daily run.** `Arena::DailyJob` queues `Arena::MonkeysJob` on the `arena` lane. While a round of the
  group runs, the job works out the whole band again. Once every round has settled, it works out the band and the
  places one last time, writes `closed_on`, and never reads that group again. Later price changes, such as a
  corrected price jump, a dividend or a refreshed history, move no finished figure. A retired agent's open round never
  settles, so it doesn't keep a band open.
- **Words.** Within the two lines: "luck alone explains it". Above the 95% line: "hard to explain by luck, so far".
  Below the 5% line: "hard to explain by bad luck alone, so far". Never "skill". A place is above only when the
  return is above the line drawn on the chart, and below only when it is under the other. The place is as of the
  last close, and the leaderboard says so beside its live returns. Setting it changes no `updated_at`, so the feed
  doesn't list past rounds again. Below 1%, the share is written to a tenth, so a round that beat five monkeys doesn't
  read as 0%.

## Consequences

- The deploy queues the job once, 15 minutes after migrating, so every group since July 2026 gets its figures with no
  manual step. Before that run, and before a new round's first one, pages show no column and no band. On a copy of
  production prices, on a laptop, the backfill of 36 groups took 38 s and 110 MB more memory. A daily run over the 8
  open groups takes about 10 s, most of it for the year's, in its own job after the agents have had their turn.
  Working out only the newest day would be quicker, but an open band then could not heal from a corrected price.
- An open round's band can move a little between two runs when a stored close changes. Its place on the leaderboard
  is the one of the last run, not of the live prices.
- With 12 agents, luck alone puts at least one ahead of 95% of its monkeys in about every other round
  (1 − 0.95¹²). The pages say so beside the column.
- The Random Monkey stays as a character, and its page says what its daily changes cost.
- An agent that trades only crypto or only commodities is still set against monkeys that can buy anything.
