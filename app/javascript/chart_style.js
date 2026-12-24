import { calendarMarks, fullDate } from "chart_calendar"
import { amountLabel, axisLabel } from "chart_figures"

// A canvas can't read the design tokens, and in the dark a filter turns it over whole: these stay the light values of
// --ink, --ink-muted, --line, --line-strong and --paper-soft.
const INK = "#0A0A0A"
const INK_MUTED = "#5A5752"
const LINE = "#D8D3C8"
const LINE_STRONG = "#B5B0A4"
const PAPER = "#FFFEFA"

const MARGIN = 0.05

const severalLines = ({ chart }) => chart.data.datasets.length > 1
// Asked for by the legend too, before the axis knows its own first and last days.
const thinnerOnceDense = ({ chart: { data, scales, width } }) => {
  const { min = 0, max = data.labels.length } = scales.x.options
  return max - min > width * 2 ? 1.25 : 2
}

const dates = {
  // Without it, bars that replace a line are cut in half at both ends.
  offset: ({ chart }) => chart.config.type === "bar",
  afterBuildTicks(scale) {
    const { ctx, chart } = scale
    ctx.font = `600 12px ${chart.options.font.family}`
    const widthOf = (lines) => Math.max(...lines.map((line) => ctx.measureText(line).width))
    scale.ticks = calendarMarks(scale.getLabels(), scale, widthOf)
  },
  border: { color: LINE_STRONG },
  grid: { drawOnChartArea: false, tickColor: LINE_STRONG, tickLength: 6 },
  ticks: {
    autoSkip: false,
    maxRotation: 0,
    callback: (_value, index, marks) => marks[index].lines,
    color: ({ tick }) => tick?.newYear ? INK : INK_MUTED,
    font: ({ tick }) => ({ weight: tick?.newYear ? 600 : 400 })
  }
}

// A bar can have a colour of its own.
const colorOf = ({ dataset, dataIndex }) => dataset.borderColor ?? [dataset.backgroundColor].flat()[dataIndex]

const amounts = {
  border: { display: false },
  grid: { color: ({ tick }) => tick?.value === 0 ? LINE_STRONG : LINE, drawTicks: false },
  ticks: { padding: 8, callback: axisLabel }
}

// The lines fill the height, with round marks across it. Chart.js would go from one round mark to another.
const fitted = {
  afterDataLimits(scale) {
    const { minDefined, maxDefined } = scale.getUserBounds()
    const margin = (scale.max - scale.min) * MARGIN
    if (!minDefined) scale.min = scale.min < 0 ? scale.min - margin : Math.max(0, scale.min - margin)
    if (!maxDefined) scale.max = scale.max > 0 ? scale.max + margin : Math.min(0, scale.max + margin)
    scale.fitted = { min: scale.min, max: scale.max }
  },
  afterBuildTicks(scale) {
    const { min, max } = Object.assign(scale, scale.fitted)
    const clearOfDates = min + (max - min) * MARGIN / 2
    scale.ticks = scale.ticks.filter(({ value }) => value === min || (value > clearOfDates && value <= max))
  }
}

// Chart.js names some of the marks of a logarithmic axis: a line without a name helps nobody.
const namedMarksOnly = ({ Ticks }) => function (...mark) {
  return Ticks.formatters.logarithmic.apply(this, mark) || null
}

// A series drawn in dots has dots beside its name too.
const marksOfLines = (generateLabels) => (chart) => generateLabels(chart).map((label) => {
  const { showLine = true } = chart.data.datasets[label.datasetIndex]
  return showLine ? label : { ...label, lineWidth: 4, lineCap: "round", lineDash: [0, 7] }
})

const pointedDay = {
  id: "pointedDay",
  beforeDatasetsDraw({ ctx, chartArea: { top, bottom }, tooltip }) {
    const [point] = tooltip?.getActiveElements() ?? []
    if (!point) return

    ctx.save()
    ctx.beginPath()
    ctx.moveTo(point.element.x, top)
    ctx.lineTo(point.element.x, bottom)
    ctx.lineWidth = 1
    ctx.strokeStyle = INK_MUTED
    ctx.stroke()
    ctx.restore()
  }
}

export function styleCharts(Chart) {
  const { defaults } = Chart
  defaults.set({
    locale: "en-US", // as most pages write their figures in both languages; the Arena sets its own
    maintainAspectRatio: false,
    animation: false,
    color: INK_MUTED,
    hoverBorderColor: (_context, { borderColor }) => borderColor
  })
  defaults.set("font", { family: getComputedStyle(document.body).fontFamily })
  defaults.set("interaction", { mode: "index", intersect: false })
  defaults.set("elements.line", { borderWidth: thinnerOnceDense })
  // The border alone fills the dot under the pointer. A function here would have the options of every day worked out.
  defaults.set("elements.point", { radius: 0, borderWidth: 2, hoverRadius: 2, hoverBorderWidth: 4 })
  defaults.set("scales.category", dates)
  defaults.set("scales.linear", { ...amounts, ...fitted })
  defaults.set("scales.logarithmic", { ...amounts, ticks: { ...amounts.ticks, callback: namedMarksOnly(Chart) } })
  defaults.set("plugins.legend", {
    display: severalLines,
    align: "start",
    labels: {
      color: INK,
      usePointStyle: true,
      pointStyle: "line",
      pointStyleWidth: 20,
      generateLabels: marksOfLines(defaults.plugins.legend.labels.generateLabels)
    }
  })
  // Assigned, not set: the fonts are getters that give copies.
  Object.assign(defaults.plugins.tooltip, {
    backgroundColor: PAPER,
    borderColor: LINE_STRONG,
    borderWidth: 1,
    cornerRadius: 4,
    caretSize: 0,
    caretPadding: 12,
    padding: 10,
    titleColor: INK_MUTED,
    titleFont: { weight: 400 },
    bodyColor: INK,
    bodyFont: { weight: 500 },
    displayColors: severalLines,
    usePointStyle: true,
    boxWidth: 8,
    boxHeight: 8,
    boxPadding: 4
  })
  Object.assign(defaults.plugins.tooltip.callbacks, {
    title: ([point]) => point && fullDate(point.label),
    label: amountLabel,
    labelColor: (item) => ({ borderColor: colorOf(item), backgroundColor: colorOf(item) })
  })
  Chart.register(pointedDay)
}
