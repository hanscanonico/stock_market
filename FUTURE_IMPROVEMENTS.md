# Future Improvements

Directions identified but not yet scheduled. Each section captures what it unlocks, estimated effort, and which existing code it builds on.

---

## 1. Indicator Caching (Structural Enabler)

**Status:** Write side shipped — read cutover deferred (see `docs/adr/0002-indicator-projection.md`)  
**Effort:** Low-Med  

Indicators are recomputed on every page load with no caching. Fine for a single chart; a bottleneck the moment you run them across many assets (screener, alerts, backtest). This is a prerequisite for all multi-asset features below.

The **write side is now built**: `indicator_snapshots` (one row per asset/date/indicator spec) is projected from an `outbox_events` feed on every sync and nightly, computed through the same `SeriesResolverService` the live path uses, and backfilled via `rake indicators:backfill_snapshots`. Only specs referenced by active `IndicatorAlert`s are projected. The alert/screener read path is **intentionally not cut over yet** — that "expand" step is deferred until measured as a hot spot.

**What remains:**
- Route the alert/screener read path through `indicator_snapshots`, falling back to on-demand computation when a snapshot is missing or lags the asset's latest OHLCV row
- Reuses: existing calculator classes, `AssetValue` history, the shipped projection pipeline

---

## 2. Cross-Asset Screener

**Status:** Not started  
**Effort:** Med-High  
**Reuses:** Calculators, Pagy, CanCanCan gating  

"Show every stock where MACD just crossed up." Applies the full indicator breadth across the whole asset universe. Classic Pro power-feature.

**What to do:**
- Screener form: pick indicator + condition + threshold
- Background or on-demand job computes the condition across all assets (depends on indicator caching)
- Results page with Pagy pagination, sortable columns
- Gate on Pro plan
- Stretch: save/name screener presets per user

---

## 3. Technical Summary

**Status:** Not started  
**Effort:** Low-Med  
**Reuses:** Calculators, presenter layer  

A confluence scorecard ("8 bullish / 3 bearish") + plain-language read-out on each asset page. Instant perceived value, especially for non-experts.

**What to do:**
- Define a fixed set of signals per indicator (e.g. RSI > 70 = overbought, price above 200 EMA = bullish trend)
- Presenter method `technical_summary` returns a struct with `bullish_count`, `bearish_count`, `neutral_count`, and a list of signal labels
- Render a scorecard widget on the asset show page
- No gating needed (good free-tier hook)

---

## 4. Strategy Backtesting

**Status:** Not started  
**Effort:** High  
**Reuses:** Calculators, `AssetValue` history  

Combine indicators into entry/exit rules, test on historical data, show win-rate and equity curve. Deepest moat in TA apps — but heaviest to build.

**What to do:**
- Strategy builder: define entry rule (e.g. RSI crosses below 30) and exit rule (RSI crosses above 70)
- Backtester iterates over `AssetValue` history, simulates trades, computes P&L, win-rate, max drawdown
- Results page: equity curve chart, trade list, summary stats
- Gate on Pro plan
- Stretch: save strategies, compare across assets

## 5. Simulation Page use agents
