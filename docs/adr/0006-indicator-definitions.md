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
- **Warmup is a tested promise.** At `rows_needed`, every comparable output must have a value within
  1% of its full-history value. OBV, ADL and VWAP accumulate from wherever the window starts and
  never settle, so `full_window` makes them load `FULL_WINDOW`, the window the alert job and
  snapshots also use. It is 650 rows because TEMA(200) cannot produce a value in fewer than about 600.

`spec/models/indicator_registry_contract_spec.rb` enforces all of this over the whole registry.

## Consequences

- A new indicator is reachable everywhere once its entry exists, and the contract spec rejects it
  until its outputs, labels and warmup are right.
- Higher warmup means more rows per scan. On 758 assets and 5.9M local rows a scan takes about 2.5s
  for RSI(14) and about 10s for TEMA(200) or OBV. Scans stay synchronous and cached for 5 minutes;
  move them to a job if production timings become a problem.
- Charts share `warmup_extra`, so they load more history and their earliest values move closer to
  the correct ones.
- Chart builders still name their own calculator. Moving them behind the definition is STO-25.
- Alerts and the screener have no parameter fields, so parameterised indicators use their defaults.
