# 0020 — A user's strategy is a rulebook, and its backtest shows what luck did

- Status: Accepted
- Date: 2026-12-21

## Context

Arena users could pick one of our strategies and tune one or two numbers. Nobody pays to tune
someone else's strategy, and a backtest only answered "what if I had entered rounds that start
again with fresh cash every week", which isn't how anyone invests.

A backtest that lets people write rules also makes it easy to fool them. On production prices, the
"50-day average above the 200-day" example turned $100,000 into $1.7M over ten years. Started five
days later, the same rules gave $1.0M. The list of stocks is also today's list, so companies that
went bust are missing from every past year.

## Decision

- **Rules are data.** `Arena::Rulebook` holds up to three buy rules, two sell rules, an asset
  category and a ranking, in the agent's or backtest's `config`. Each `Arena::Rule` is the same
  condition the alerts and the screener use (`ScreenerCriteria`), so an indicator behaves the same
  everywhere. No code or formula is ever evaluated.
- **A period can be any number of days**, not only the ones that the charts offer: the 2-day RSI and the
  9- and 21-day averages are strategies people know. The Arena, the alerts and the screener compute their
  indicators from the bars each time, so nothing has to be stored for a new period.
  `IndicatorConfig#workable_periods` stops where the 1,010 bars they read no longer settle the indicator
  (111 days for the RSI, 250 at most).
- **One strategy class runs them all.** `Strategies::CustomRules` buys when every buy rule holds
  and sells once any sell rule does. Without sell rules it sells when a buy rule stops being true.
  An answer the data can't give never sells. The ranking only fills free slots, and slots
  without a match stay in cash. An asset is only bought or sold on a day it has a price: the Arena's
  days include crypto weekends, when the same Friday close would be traded again. A round's first day is the
  exception: it buys at the last close, where its benchmark starts too.
- **Both engines answer the rules.** `StoredMarket#signals` and `Replay::Market#signals` ask the same
  question of the same bars, and the parity spec covers them. Averages that never forget their first
  bar (EMA, MACD, ADX) differ slightly, because the replay reads further back: `rule_spec` holds them
  within 0.5%, and on random prices the two answered differently about one day in 1,500. A replay computes each side once over the bars it
  has loaded, which is only right because no allowed indicator reads a later bar. `rule_spec` checks
  every indicator for that. Indicators computed over the whole history are refused.
- **A rulebook can name its assets.** Up to ten `symbols` replace the category, and
  `UniverseService.candidates` keeps to them, so both engines and the limits work as before. It holds no
  more places than assets. A strategy on one asset is measured against holding that asset, in dollars,
  and the equal split is left out because it would be the same line. Several assets of one category use
  that category's benchmark, and a mix uses SPY.
- **A backtest is one long run by default** (`continuous`), told year by year. Rounds remain for
  copying the live Arena.
- **Two checks sit next to every result:**
  - the **equal split**: the stake spread over every asset the strategy could have bought, again
    each year, at no cost (`Replay::EvenSplit`). It has the same hindsight as the strategy, so
    beating SPY but not the split means the list did the work;
  - the **later starts**: the same rules begun 5, 10, 15 and 20 days later, as a range, and how many
    of them made more than holding the benchmark from the same day. They run only for users' rules, in
    one long run of at least 250 days. Ends more than a quarter apart are called luck, unless holding
    from those days explains the gap.
- **A gap under half a percent a year is called a tie** (`LevelWithHolding`): the taxes on the sales
  would often outweigh it. The worst fall of each is said right after, since it is what most rules
  change. Counts over many tests, and the tables beside them, still go by the dollar.

## Consequences

- Dead companies stay missing. The page says so, and the equal split measures part of the effect.
- Ten years over 585 stocks take 30 to 60 seconds and about 800 MB, later starts included. The
  strategy keeps each day's verdict, so the later starts only differ in what they hold.
- The equal split of a category is priced once a week and on the last day, so its line is coarser
  than the others and no drawdown is shown for it. That of a few chosen assets is priced every day
  since 2026-12-28, as the strategy already reads their prices, and its worst drop is shown next to
  the strategy's. Those who defend timing the market often say that it falls less, even when it
  earns less, and this answers them. Such a split starts each year on the first day with prices, and
  that of a category on the first one it is priced on, up to a week later.
- An agent on chosen assets that stop quoting keeps them at their last price: the exit for stale
  holdings (ADR 0017) needs another asset of the same category in the agent's list to tell a delisting
  from an outage.
- Backtests run before this date have neither check, and their pages leave them out.
