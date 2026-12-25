// The browser would name most currencies its own way, as "$CA" for "C$".
function money(value, format, { chart }) {
  const parts = new Intl.NumberFormat(chart.options.locale, format).formatToParts(value)
  return parts.map((part) => part.type === "currency" ? format.symbol : part.value).join("")
}

// A nonzero amount under one unit in size takes the most decimals of its format, or those of four significant digits,
// else the least, as in SmallNumber.
export function amount(value, scale) {
  const { format } = scale.options.ticks
  if (format?.style !== "currency") return scale.getLabelForValue(value)
  if (format.minimumFractionDigits === format.maximumFractionDigits) return money(value, format, scale)

  const underOne = value !== 0 && Math.abs(value) < 1
  const least = underOne ? format.maximumFractionDigits : format.minimumFractionDigits
  const most = underOne ? Math.min(8, Math.max(least, 3 - Math.floor(Math.log10(Math.abs(value))))) : least
  return money(value, { ...format, minimumFractionDigits: least, maximumFractionDigits: most }, scale)
}

// Returning nothing leaves the line to Chart.js.
export function amountLabel({ chart, dataset, datasetIndex, parsed }) {
  if (dataset.label) return `${dataset.label}: ${amount(parsed.y, chart.getDatasetMeta(datasetIndex).yScale)}`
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
  return money(value, { ...format, minimumFractionDigits: digits, maximumFractionDigits: digits }, this)
}

// A pane's axis has the width of the price axis, which would cut 500,000,000.
export function paneAxisLabel(value, index, ticks) {
  if (ticks.every((tick) => Math.abs(tick.value) < 1e5)) return axisLabel.call(this, value, index, ticks)

  const options = { notation: "compact", maximumFractionDigits: 2 }
  return new Intl.NumberFormat(this.chart.options.locale, options).format(value)
}
