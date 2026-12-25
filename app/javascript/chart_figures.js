// A nonzero amount under one unit in size takes the most decimals of its format, or four digits if they cut it short,
// else the least, as in format_asset_price. Without an answer here, Chart.js writes its own line.
export function amountLabel({ chart, dataset, datasetIndex, parsed }) {
  const { format } = chart.getDatasetMeta(datasetIndex).yScale.options.ticks
  if (!(format?.minimumFractionDigits < format?.maximumFractionDigits)) return

  const underOne = parsed.y !== 0 && Math.abs(parsed.y) < 1
  const digits = underOne ? decimalsUnderOne(parsed.y, format.maximumFractionDigits) : format.minimumFractionDigits
  const options = { ...format, minimumFractionDigits: digits, maximumFractionDigits: digits }
  return `${dataset.label}: ${new Intl.NumberFormat(chart.options.locale, options).format(parsed.y)}`
}

function decimalsUnderOne(amount, decimals) {
  if (Number(amount.toFixed(decimals)) === amount) return decimals

  return decimals - 1 - Math.floor(Math.log10(Math.abs(amount)))
}

// Chart.js writes three decimals at most, so a small value reads 0 or -0. Returning nothing leaves the label to it.
export function indicatorLabel({ chart, dataset, parsed: { y } }) {
  if (Math.abs(y) >= 1) return

  const figure = new Intl.NumberFormat(chart.options.locale, { maximumSignificantDigits: 4 }).format(y || 0)
  return `${dataset.label}: ${figure}`
}

// The format of a money axis has the decimals of the tooltip; the marks need those that tell them apart.
export function axisLabel(value, index, ticks) {
  const { format } = this.options.ticks
  if (format?.style !== "currency") return window.Chart.Ticks.formatters.numeric.call(this, value, index, ticks)

  const step = ticks.length > 1 ? Math.abs(ticks[1].value - ticks[0].value) : 0.01
  const needed = Math.ceil(-Math.log10(step) - 1e-6)
  const digits = needed > 0 ? Math.max(needed, 2) : 0
  const options = { ...format, minimumFractionDigits: digits, maximumFractionDigits: digits }
  return new Intl.NumberFormat(this.chart.options.locale, options).format(value)
}

// A pane's axis has the width of the price axis, which would cut 500,000,000.
export function paneAxisLabel(value, index, ticks) {
  if (ticks.every((tick) => Math.abs(tick.value) < 1e5)) return axisLabel.call(this, value, index, ticks)

  const options = { notation: "compact", maximumFractionDigits: 2 }
  return new Intl.NumberFormat(this.chart.options.locale, options).format(value)
}
