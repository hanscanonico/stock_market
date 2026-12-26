// The browser would name most currencies its own way, as "$CA" for "C$".
function money(value, format, { chart }) {
  const parts = new Intl.NumberFormat(chart.options.locale, format).formatToParts(value)
  return parts.map((part) => part.type === "currency" ? format.symbol : part.value).join("")
}

const formatOf = (dataset, scale) => dataset?.format ?? scale.options.ticks.format

// A nonzero amount under one unit in size takes the most decimals of its format, or those of four significant digits,
// else the least, as in SmallNumber.
export function amount(value, scale, dataset) {
  const format = formatOf(dataset, scale)
  if (format?.style !== "currency") return scale.getLabelForValue(value)
  if (format.minimumFractionDigits === format.maximumFractionDigits) return money(value, format, scale)

  const underOne = value !== 0 && Math.abs(value) < 1
  const least = underOne ? format.maximumFractionDigits : format.minimumFractionDigits
  const most = underOne ? Math.min(8, Math.max(least, 3 - Math.floor(Math.log10(Math.abs(value))))) : least
  return money(value, { ...format, minimumFractionDigits: least, maximumFractionDigits: most }, scale)
}

const NARROW = 480
const MILLION = 1e6

// "$4.94B" on a phone. A percentage has less decimals as it grows, as in the strips of returns.
export function shortAmount(value, scale, dataset) {
  const format = formatOf(dataset, scale)
  const size = Math.abs(value)
  if (format?.unit === "percent") {
    const digits = size < 100 ? 2 : size < 1000 ? 1 : 0
    return money(value, { ...format, minimumFractionDigits: digits, maximumFractionDigits: digits }, scale)
  }
  if (scale.chart.width >= NARROW || size < MILLION) return amount(value, scale, dataset)

  return money(value, { ...format, notation: "compact", maximumSignificantDigits: 3 }, scale)
}

// What is just under a million, in full, can take more room than both ends of a line, which are short or small.
export function longestAmounts(extremes) {
  const [lowest, highest] = extremes
  return lowest < MILLION && highest >= MILLION ? [...extremes, MILLION - 1] : extremes
}

// Returning nothing leaves the line to Chart.js.
export function amountLabel({ chart, dataset, datasetIndex, parsed }) {
  if (dataset.label) return `${dataset.label}: ${amount(parsed.y, chart.getDatasetMeta(datasetIndex).yScale, dataset)}`
}

// Chart.js writes three decimals at most, so a small value reads 0 or -0. Returning nothing leaves the label to it.
export function indicatorLabel({ chart, dataset, parsed: { y } }) {
  if (Math.abs(y) >= 1) return

  const figure = new Intl.NumberFormat(chart.options.locale, { maximumSignificantDigits: 4 }).format(y || 0)
  return `${dataset.label}: ${figure}`
}

// "$20K" rather than "$20,000" on a phone, where the names of the lines take room too.
const inThousands = ({ chart: { width, data: { datasets } } }, ticks) => (
  width < NARROW && datasets.some(({ name }) => name) && ticks.every(({ value }) => value % 1000 === 0)
)

// The format of a money axis has the decimals of the tooltip; the marks need those that tell them apart.
export function axisLabel(value, index, ticks) {
  const { format } = this.options.ticks
  if (format?.unit !== "percent" && inThousands(this, ticks)) {
    return money(value, { ...format, notation: "compact", minimumFractionDigits: 0, maximumFractionDigits: 3 }, this)
  }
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
