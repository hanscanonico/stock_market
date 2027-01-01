# 0006 — One indicator definition with named outputs

- Status: Accepted
- Date: 2026-10-30

## Context

Only 6 of the 48 indicators could be alerted on, screened or projected. Calculators
returned three different shapes (a flat array, a hash of arrays, an array of hashes), so
`SeriesResolverService` reflected on each calculator's `initialize` and inspected its result.
The alert metric keys were typed by hand and nothing checked them against the calculators.

The screener also loaded too little history. Its row formula ignored the compare series, gave
some indicators no warmup at all, and left others far from their full-history value, so a scan
could disagree with the chart beside it or never match.

## Decision

- **The `config/indicators.yml` entry is the definition.** Each one names its `calculator`, its
  `outputs` (name to label key) and its inputs. Readers go through `IndicatorConfig#compute` and
  never learn how a calculator is called.
- **Every calculator returns named series:** `{ name: [values aligned with asset_values] }`, with
  `{ value: [...] }` for a single series. Existing output keys are unchanged, so stored alerts and
  snapshot `spec_key`s stay valid.
- **Inputs are declared, not discovered.** A period comes from the listed periods, except where
  `fixed_period` says the listed period is only a chart placeholder (MACD, PPO). Params come from
  `params`, and `resolve_params` drops undeclared keys and casts the rest to the declared types.
- **All 48 are open to alerts and the screener.** There is no allowlist, because it would recreate
  the split this removes. `lagging_outputs` (Ichimoku's Chikou) stay on the chart but out of the
  forms: the last value of a line plotted 26 bars back is simply today's close, so "Chikou above
  Kijun" would not mean what it says.
- **A price is compared with the channel of the bar before** (added 2026-12-27). A Donchian channel takes in the
  day's own high and low, so a close can't leave it: "price above the upper band" never held, in an alert, a screen
  or an Arena strategy. `around_the_close` names such outputs (Heikin Ashi's high and low too). A condition between
  one of them and the price reads its value on the previous bar, as breakout systems do, and its sentence says so. The
  chart still draws each day's own channel. The contract spec holds every line a price is compared with to being
  passed in both directions.
- **Some values mean the same on any asset** (added 2027-01-01). `unitless` marks the indicators that don't change with
  an asset's price, currency or volume, such as the RSI. Only those rank assets against a number, as the screener does
  for what came closest. The contract spec multiplies prices and volumes to hold every entry to it, both ways.
- **Warmup is a tested promise.** At `rows_needed`, every alert output must have a value within 1% of
  its full-history value, measured against the output's typical size because a share of the value
  itself explodes where a series crosses zero. Smoothed indicators settle over a multiple of their
  period, so they declare `warmup_periods`; `warmup_extra` covers fixed lookbacks.
- **Crossings are held too** (added 2026-12-24). A drift under 1% can still move the day two lines cross, which is
  what an alert or a screen reports. So at `rows_needed`, at most 3% of an indicator's crossings on the contract
  spec's histories, with the price or between its own lines, may fall on another day than with the whole history.
- **Every condition reads a series from its own `rows_needed` window** ending at the evaluated bar,
  for alerts, screens and snapshots alike, so the same series has one value on a bar whoever asks.
  `FULL_WINDOW` is 1010 rows, the cap: TEMA(200) needs 1005 to settle. OBV, ADL and VWAP accumulate
  from wherever the window starts and never settle, so `full_window` gives them the whole cap.

`spec/models/indicator_registry_contract_spec.rb` enforces all of this over the whole registry. Its
fixtures include trends, collapses and volatility regime changes: a driftless random walk passed
warmups that left 30% of real assets more than 1% off on EMA(200).

## Evidence

Warmups were tuned on 80 real assets with at least 2000 rows of history, comparing each indicator's
largest period at `rows_needed` against the asset's whole history. Every indicator is within 1% on
all of them except Klinger, where `^XAX` stays about 10% off at any row count tried up to 2000, and
Parabolic SAR, which holds on the last bar but not on every bar before it (below).

Parabolic SAR can carry its starting point across several trends, since each new trend starts
from the previous trend's extreme, which a short window may have tracked differently. It was measured
on 713 real assets with at least 2000 rows, leaving out LUNC-USD, whose stored prices round to 0 or
0.0001. On their last bar, 45 rows (its old `warmup_extra` of 40) left 47 more than 1% off, 85 left 5,
105 left 1, and 110 or more left none; 130 keeps a margin above that. Other bars still miss: over the
last 250 bars of the same assets, 135 rows left 116 of 178,250 over 1% (0.065%, on 11 assets, worst
20%), and over 50 seeds of each contract-spec history, 13 of 475,000 (worst 16%).

Crossings were measured on 713 real assets with 2050 rows, over their last 15 days, counting those missed and those
invented. With the earlier warmups, Heikin-Ashi's open against its close had 267 wrong for 2,951 true crossings, the
price against KAMA 175 for 3,619, against Double EMA (20 and 50) 70 for 2,832 and against the middle Keltner line 77
for 1,354. With the present ones they have 0, 0, 19 and 10.

## Consequences

- A new indicator is reachable everywhere once its entry exists, and the contract spec rejects it
  until its outputs, labels and warmup are right.
- Higher warmup means more rows per scan. On 758 assets and 5.9M local rows a scan takes about 3s for
  RSI(14) and about 14s for TEMA(200), OBV, ADL or VWAP, against about 4s for SMA(200), which is
  unchanged. Scans stay synchronous and cached for 5 minutes; move them to a job if production timings
  become a problem.
- Charts use the same warmup, so they load more history and their earliest values move closer to the
  correct ones.
- Charts compute through the definition too (STO-32). The entry's `datasets` list says what the chart draws, in
  drawing order: each item names an `output`, a `label` (the abbr by default; the period is appended when the
  indicator takes one), a fixed `color` (otherwise the period's palette colour) and a `style` of Chart.js dataset keys
  that reach the browser verbatim. An entry without `datasets` draws its `value` output under its abbr.
  `Indicators::ChartDatasetsService` renders them from `IndicatorConfig#compute`. The only rendering that cannot be
  declared is bar colouring, so a histogram names its rule in `bars_by`: `sign` (MACD, PPO) or `change` (Awesome Oscillator).
- The price chart tags each overlay dataset with its indicator's kind and replaces or removes overlays by that tag, so
  a label never decides what is removed, whatever the asset is called. Overlay labels still start with their abbr, so
  the legend names the indicator; the contract spec enforces it.
- Pane chart settings also live in the entry, under `pane`. Their keys stay camelCase (`yMin`, `zeroLine`)
  because they reach the one pane controller verbatim as a Stimulus value, with no translation layer.
- Each period's colour lives in the entry too, under `palette`, keyed by period. Datasets draw lines from
  it and the period chips set it inline as `--dot-color`. These colours are chart data that Chart.js
  needs as literals, so they are a deliberate exception to the design-token rule and have no CSS token.
- Ability names, the i18n namespace and gate message keys follow from the kind and are computed by
  `IndicatorConfig`, not stored.
- Alerts and the screener have no parameter fields, so parameterised indicators use their defaults.
