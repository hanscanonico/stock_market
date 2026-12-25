import { DAY, fullDates, month, week, year } from "chart_calendar"
import { amount, amountLabel } from "chart_figures"

// What one candle can cover, and how many days that is.
const SPANS = [
  { name: "day", days: 1, of: (day) => day },
  { name: "week", days: 7, of: week },
  { name: "month", days: 30.4, of: month },
  { name: "quarter", days: 91.3, of: (day) => Math.floor(month(day) / 3) },
  { name: "year", days: 365, of: year },
  { name: "decade", days: 3652, of: (day) => Math.floor(year(day) / 10) }
]

// In pixels: the least from one candle to the next, and half of the widest body.
const ROOM = 4.5
const HALF_BODY = 6

// Draws the first series, which then has candles, [open, low, high] for each of its closes, over as many days each as
// leaves them room. The day in progress has no opening price, and its low and high can be unknown.
export const candles = {
  id: "candles",
  defaults: { shown: false, words: {} },
  beforeUpdate(chart) {
    chart.candles = null
  },
  afterDataLimits(chart, { scale }, { shown }) {
    if (!shown || scale.id !== "y") return

    chart.candles = inView(chart)
    scale.min = Math.min(scale.min, ...chart.candles.list.map(({ low }) => low))
    scale.max = Math.max(scale.max, ...chart.candles.list.map(({ high }) => high))
  },
  beforeDatasetsDraw(chart) {
    if (chart.candles) draw(chart)
  },
  // Chart.js leaves out the line that they replace.
  beforeDatasetDraw: ({ candles }, { index }) => !candles || index > 0
}

// For a chart about to be created, or its options since. +words+ are those of the tooltip.
export function showCandles(options, shown, words) {
  options.plugins.candles = { shown, words }
  options.plugins.pointedDay = { across }
  options.plugins.tooltip = {
    callbacks: {
      title: ([point]) => point && daysAt(point),
      label: (item) => pricesAt(item) ?? amountLabel(atTheClose(item))
    }
  }
  // The first and the last candle stand on the ends of the axis, half of them beyond.
  options.layout = { padding: { right: shown ? HALF_BODY + 1 : 0 } }
  options.scales.y.ticks.padding = shown ? HALF_BODY * 2 + 2 : undefined
}

const candleAt = ({ candles }, day) => candles?.list.find(({ from, to }) => from <= day && day <= to)

const centreOf = ({ from, to }, { scales: { x } }) => (
  Math.floor((x.getPixelForValue(from) + x.getPixelForValue(to)) / 2) + 0.5
)

function across(chart, { index, element }) {
  const candle = candleAt(chart, index)
  return candle ? centreOf(candle, chart) : element.x
}

function daysAt({ chart, dataIndex }) {
  const { labels, unfinished } = chart.data
  const { from, to } = candleAt(chart, dataIndex) ?? { from: dataIndex, to: dataIndex }
  const days = fullDates(labels[from], labels[to])
  return labels[to] === unfinished?.day ? `${days}, ${unfinished.note}` : days
}

function pricesAt({ chart, dataIndex, datasetIndex }) {
  const candle = datasetIndex === 0 && candleAt(chart, dataIndex)
  if (!candle) return

  const { open, high, low, hasRange, to, close } = candle
  const last = chart.data.labels[to] === chart.data.unfinished?.day ? "price" : "close"
  const { words } = chart.options.plugins.candles
  return Object.entries({ open, ...(hasRange && { high, low }), [last]: close })
    .filter(([, price]) => price !== null)
    .map(([name, price]) => `${words[name]} ${amount(price, chart.scales.y)}`)
}

// The last value that an indicator over the candles has under the one pointed at.
function atTheClose(item) {
  const candle = candleAt(item.chart, item.dataIndex)
  if (!candle) return item

  const y = item.dataset.data.slice(candle.from, candle.to + 1).findLast((value) => value !== null)
  return { ...item, parsed: { y: Number(y) } }
}

function inView({ width, data, scales: { x } }) {
  const { labels } = data
  const { min, max, minDefined, maxDefined } = x.getUserBounds()
  const [first, last] = [minDefined ? min : 0, maxDefined ? max : labels.length - 1]
  const elapsed = (Date.parse(labels[last]) - Date.parse(labels[first])) / DAY
  const span = SPANS.find(({ days }) => Math.min(elapsed / days, last - first) * ROOM <= width) ?? SPANS.at(-1)
  const centred = ({ from, to }) => from + to >= first * 2 && from + to <= last * 2
  return { span: span.name, list: grouped(data, span.of, first, last).filter(centred) }
}

// Whole parts, so that the candles at the ends of a zoomed chart keep all their days.
function grouped({ labels, datasets: [{ data, candles }] }, partOf, first, last) {
  const groups = []
  let start = first
  while (start > 0 && partOf(labels[start - 1]) === partOf(labels[first])) start--

  for (let i = start, part; i < labels.length; i++) {
    const [open, low, high] = candles[i]
    const close = Number(data[i])
    const current = partOf(labels[i])
    if (current !== part && i > last) break
    if (current !== part) groups.push({ from: i, open, low: close, high: close, hasRange: true })
    part = current

    const group = groups.at(-1)
    group.to = i
    group.close = close
    group.low = Math.min(group.low, low ?? close)
    group.high = Math.max(group.high, high ?? close)
    group.hasRange &&= low !== null
  }
  return groups
}

// Hollow for a rise and solid for a fall, which tells them apart without the colors.
function draw(chart) {
  const { ctx, candles: { list }, chartArea, data: { datasets: [{ trends }] }, options, scales: { x, y } } = chart
  const usual = Math.min(Math.floor(chartArea.width / list.length * 0.35), HALF_BODY)

  ctx.save()
  ctx.lineWidth = 1
  list.forEach((candle) => {
    const { from, to, open, low, high, close } = candle
    const centre = centreOf(candle, chart)
    // A week that starts or ends with the chart can have a day or two of its own.
    const half = Math.min(usual, Math.floor((x.getPixelForValue(to + 1) - x.getPixelForValue(from)) / 2))
    const start = open ?? close
    const falling = close < start
    const [top, bottom] = [Math.max(start, close), Math.min(start, close)]
      .map((price) => Math.floor(y.getPixelForValue(price)) + 0.5)
    const { borderColor } = falling ? trends.falling : trends.rising
    ctx.strokeStyle = ctx.fillStyle = open === null ? options.color : borderColor

    ctx.beginPath()
    ctx.moveTo(centre, y.getPixelForValue(high))
    ctx.lineTo(centre, y.getPixelForValue(low))
    ctx.stroke()
    if (falling) ctx.fillRect(centre - half, top, half * 2, bottom - top)
    else ctx.clearRect(centre - half, top, half * 2, bottom - top)
    ctx.strokeRect(centre - half, top, half * 2, bottom - top)
  })
  ctx.restore()
}
