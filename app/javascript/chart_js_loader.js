// The UMD bundle self-registers window.Chart on import, so a resolved import alone doesn't prove it's
// there. Silent: callers warn with their own context.
export async function loadChartJs() {
  try {
    await import("chart.js")
  } catch {
    return false
  }
  if (typeof window.Chart === "undefined") return false

  window.Chart.defaults.locale = "en-US" // as most pages write their figures in both languages; the Arena sets its own
  window.Chart.defaults.scales.linear.ticks.callback = axisLabel
  window.Chart.defaults.plugins.tooltip.callbacks.label = amountLabel
  return true
}

// A nonzero amount under one unit in size takes the most decimals of its format, else the least, as in
// format_asset_price. Without an answer here, Chart.js writes its own line.
function amountLabel({ chart, dataset, datasetIndex, parsed }) {
  const { format } = chart.getDatasetMeta(datasetIndex).yScale.options.ticks
  if (!(format?.minimumFractionDigits < format?.maximumFractionDigits)) return

  const underOne = parsed.y !== 0 && Math.abs(parsed.y) < 1
  const digits = underOne ? format.maximumFractionDigits : format.minimumFractionDigits
  const options = { ...format, minimumFractionDigits: digits, maximumFractionDigits: digits }
  return `${dataset.label}: ${new Intl.NumberFormat(chart.options.locale, options).format(parsed.y)}`
}

// Chart.js writes three decimals at most, so a small value reads 0 or -0. Returning nothing leaves the label to it.
export function indicatorLabel({ chart, dataset, parsed: { y } }) {
  if (Math.abs(y) >= 1) return

  const figure = new Intl.NumberFormat(chart.options.locale, { maximumSignificantDigits: 4 }).format(y || 0)
  return `${dataset.label}: ${figure}`
}

// The format of a money axis has the decimals of the tooltip; the marks need those that tell them apart.
function axisLabel(value, index, ticks) {
  const { format } = this.options.ticks
  if (format?.style !== "currency") return window.Chart.Ticks.formatters.numeric.call(this, value, index, ticks)

  const step = ticks.length > 1 ? Math.abs(ticks[1].value - ticks[0].value) : 0.01
  const needed = Math.ceil(-Math.log10(step) - 1e-6)
  const digits = needed > 0 ? Math.max(needed, 2) : 0
  const options = { ...format, minimumFractionDigits: digits, maximumFractionDigits: digits }
  return new Intl.NumberFormat(this.chart.options.locale, options).format(value)
}
