# Glossary

## Indicators

- **Indicator definition**: one entry in `config/indicators.yml`, loaded as an `IndicatorConfig`. It is the single place that says what an indicator takes and outputs. See ADR-0006.
- **Output**: one named series an indicator produces, such as MACD's `signal`. A single-series indicator has one output, `value`.
- **Lagging output**: an output plotted behind the bar it was computed from, such as Ichimoku's `chikou`. It stays on the chart but is not offered in alerts or the screener.
- **Alert output**: an output offered in alerts and the screener, meaning every output except the lagging ones (`alert_outputs`).
- **Warmup**: the extra history an indicator needs before its latest value settles, declared as `warmup_periods` (a multiple of its period) and `warmup_extra` (a fixed number of rows).
- **Chart window**: what one asset chart shows (asset, date range, comparison, display currency) and its series converted into that currency, resolved once by `Assets::ChartWindow` for the asset page, the chart endpoint and the indicator endpoint. Unrelated to the full window.
- **Full window**: the fixed history (`IndicatorConfig::FULL_WINDOW`) used by indicators that never settle.
- **Condition**: a rule about an asset's series that an alert, a screen or a saved screen tests, such as "RSI(14) crosses above 30" or "EMA(50) is above EMA(200)". It compares an output with a threshold or with another series.
- **Evaluated bar**: the asset's latest stored bar, the one a condition is tested on. Both sides are read on it, except a channel that the price is compared with, read on the bar before (`docs/adr/0006-indicator-definitions.md`), and a crossing compares it with the stored bar just before it. Each series is computed from its own warmup-sized history ending there, so every caller gets the same value for the same series on the same bar.
- **Can't tell**: a condition's answer when a side has no value on the evaluated bar (or on the bar before, for a crossing), or when evaluating the asset failed. It is neither "holds" nor "doesn't hold".
- **Price alert**: a price a user waits for on one asset, above the current one (a rise) or below it (a fall). It is checked every five minutes against the current price, and goes off once. See ADR-0030.
- **Big move**: a change since the last close, up or down, of at least the percentage a user chose for their whole watchlist. It is emailed at most once a day for each asset. See ADR-0031.
- **Cooldown**: how long a user sets an alert to stay quiet after it fires, counted in whole days from the date it fired and rounded up, because closes come once a day: 24 h lets it fire again from the next day's first run, 25 h to 48 h two days later. Even 1 h keeps an alert that fired at 07:00 quiet at the 10:50 run of that day. An alert also never fires twice for the same evaluated bar, whatever the cooldown.

## Market data

- **Price source**: anything that answers `fetch(symbol:, since:)` with price rows (`PriceSources::`), and names itself with `name` for the sync attempt. Yahoo in production, through the in-app Ruby client (ADR-0010); a CSV file for rake imports; in memory in specs.
- **No data**: a source's final answer that it has no prices for a symbol (`PriceSources::NoDataError`). Never inferred from an empty result alone, which is a fetch failure: Yahoo's adapter answers no data only with proof, such as its "No data found" or `^GSPC` having bars while the symbol has none. Rows that come back but are all unusable do count. See ADR-0001 and ADR-0010.
- **Fetch failure**: a transient failure to reach a source (`PriceSources::FetchError`), retried by the sync jobs.
- **Finished session**: a trading day whose session has closed. A sync stores only these; a bar still trading waits for the next sync. See ADR-0009.
- **Revision**: a re-read bar whose close no longer matches the stored one. Splits and dividends revise every earlier bar, so a revision makes the sync replace the asset's full history. See ADR-0009.
- **Peer**: an instrument of the same category whose daily changes had a correlation of at least 0.5 with those of another over the past year (`AssetPeer`). See ADR-0034.
- **Successor**: the symbol Yahoo quotes an instrument under once its old symbol stops working, listed in `config/symbols/successors.yml`.

## Arena

- **Quote**: an asset's newest trusted close on or before a day, in its own currency and in USD, with a reason when the day's own close can't be used (`Arena::Quotes`). See ADR-0015.
- **Carried position**: a held position valued from a quote that has a reason, at its trusted close or its USD entry price, not at 0. Trading never uses such a quote. See ADR-0015.

- **Benchmark**: what an agent is compared with, bought at its first close and held with no costs (`Arena::Benchmark`). SPY for the leaderboard and agent pages; a backtest of a commodity or crypto strategy uses gold or bitcoin. Not an agent, so it has no rank. See ADR-0019.
- **Rulebook**: a user's own strategy: what to buy, when to sell, which assets and which matches first (`Arena::Rulebook`). Each of its **rules** is one indicator condition, the same as in alerts and the screener. See ADR-0020.
- **Mix**: a user's own strategy without rules: assets held at set percentages and brought back to them on a schedule (`Arena::Mix`). See ADR-0040.
- **Rotation**: a user's own strategy that holds the assets of a list that rose the most over some months, and chooses again on a schedule (`Arena::Rotation`). Its **refuge** is what it holds in place of one that fell: an asset or cash. See ADR-0041.
- **Recipe**: a strategy that users write themselves: a rulebook, a mix or a rotation (`Arena::Recipe`)
- **Classic strategy**: a well-known mix, such as the 60/40, or a well-known rotation, such as dual momentum, that the site tests and renews for everyone to read (`Arena::Classic`, `config/arena_portfolios.yml`, `config/arena_rotations.yml`). All of them run from the same day. Never a user's own holdings
- **Decision**: what an agent should hold from a day on, best first, made outside the engine (`Arena::Decision`): by Claude for the house's agents, for one day, or by the AI assistant of a member for theirs, where it is a **list** of **picks** that stands until the next one. See ADR-0005 and ADR-0036.
- **Equal split**: the stake spread over every asset a strategy could have bought, again each year, at no cost (`Arena::Replay::EvenSplit`). Separates what the rules did from what the list did. See ADR-0020. Beside a mix stands the same one never rebalanced instead.
- **Saved backtest**: one its owner gave a name, which only they and their AI assistant see. Those without one are kept too. See ADR-0013.
- **Later starts**: the same rules begun a few days later, to show how much of a backtest is the luck of its start date. See ADR-0020.
- **Paused agent**: one beyond the free plan's limit since its owner's Pro ended (`arena_agents.paused_at`). It keeps what it holds, still valued each day, and no longer trades. See ADR-0014.
- **Edge**: an agent's return minus the benchmark's over the same days, in percentage points.
- **Track record**: an agent's settled rounds, each with its return, the benchmark's and its rank.
- **Equity curve**: an agent's value over time with each settled round's growth carried into the next, though every round restarts from fresh cash (`Arena::EquityCurve`).

## Operations

- **Feature flag**: a Flipper feature, switched at `/admin/flipper`. A percentage of actors covers a stable share of keys, such as asset symbols, and raising it keeps the keys it already covered. See ADR-0011.

## AI assistants

- **Connected assistant**: an AI assistant whose user signed in from it and approved it (`Assistants::Connection`). It works until they disconnect it. See ADR-0035.
- **Access token**: what a user gives an AI assistant that can't open a page to sign in (`AccessToken`). A user has as many as they like, each with a name. See ADR-0035.
- **Assistant call**: one tool used by an assistant for its user, counted for the day on both plans (`AssistantUsage`). Greetings and lists of tools don't count.
- **Fair use**: the pace and the caps that bound "unlimited", the same on both plans, such as 30 assistant calls a minute.

## Growth

- **Funnel event**: one of the six steps a user takes from signup to subscription, sent to PostHog by the server through `Funnel::TrackService`, and only with their consent. See ADR-0008.
- **Activation**: a user's first watchlist item, alert, saved screen, followed strategy or start of the emails about Claude, whichever comes first. This is an interim definition, to be tested against "portfolio saved and first digest opened" once a portfolio exists.
- **Paywall view**: a signed-in free user opening the pricing page, `/pricing`.
