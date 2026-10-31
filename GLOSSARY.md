# Glossary

## Indicators

- **Indicator definition**: one entry in `config/indicators.yml`, loaded as an `IndicatorConfig`. It is the single place that says what an indicator takes and outputs. See ADR-0006.
- **Output**: one named series an indicator produces, such as MACD's `signal`. A single-series indicator has one output, `value`.
- **Lagging output**: an output plotted behind the bar it was computed from, such as Ichimoku's `chikou`. It stays on the chart but is not offered in alerts or the screener.
- **Warmup**: the extra history an indicator needs before its latest value settles, declared as `warmup_extra`.
- **Full window**: the fixed history (`IndicatorConfig::FULL_WINDOW`) the alert job and snapshots load, and that indicators which never settle also use in the screener.
