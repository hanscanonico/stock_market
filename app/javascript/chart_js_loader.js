// The UMD bundle self-registers window.Chart on import, so a resolved import alone doesn't prove it's
// there. Silent: callers warn with their own context.
export async function loadChartJs() {
  try {
    await import("chart.js")
  } catch {
    return false
  }
  if (typeof window.Chart === "undefined") return false

  window.Chart.defaults.locale = "en-US" // pages write their figures so in both languages
  window.Chart.defaults.scales.linear.ticks.callback = axisLabel
  return true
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
