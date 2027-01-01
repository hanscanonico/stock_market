import { longestAmounts, shortAmount } from "chart_figures"

// In pixels, and the most that a name takes of the chart's width.
const LONGEST_NAME = 120
const MOST = 0.28
const MARK = 3
const BESIDE = 14
const LINE = 14
const GAP = 4

const REGULAR = 400
export const BOLD = 600

export const setFont = ({ ctx, options }, weight) => { ctx.font = `${weight} 12px ${options.font.family}` }
export const widest = ({ ctx }, texts) => Math.max(0, ...texts.map((text) => ctx.measureText(text).width))

// Hidden ones too, so that drawing one later keeps the chart's width.
const namedLines = ({ data: { datasets } }) => (
  datasets.flatMap((dataset, index) => dataset.name ? [{ dataset, index }] : [])
)

function cut(text, fits) {
  if (fits(text)) return text

  const letters = [...text]
  while (letters.length > 1 && !fits(`${letters.join("")}…`)) letters.pop()
  return `${letters.join("").trimEnd()}…`
}

// The names of up to three lines have room for a third row.
const mostRows = (chart) => namedLines(chart).length > 3 ? 2 : 3

// On several rows once too long for one.
function rowsOf(chart, name) {
  const { ctx, width } = chart
  const most = Math.min(LONGEST_NAME, width * MOST)
  const fits = (text) => ctx.measureText(text).width <= most
  setFont(chart, BOLD)
  const last = mostRows(chart)
  const [start, ...words] = name.split(" ")
  const rows = [start]
  for (const word of words) {
    const longer = `${rows.at(-1)} ${word}`
    if (rows.length === last || fits(longer)) rows.splice(-1, 1, longer)
    else rows.push(word)
  }
  return rows.map((row) => cut(row, fits))
}

function extremes(values) {
  let [lowest, highest] = [Infinity, -Infinity]
  for (const value of values) {
    if (value === null) continue
    if (value < lowest) lowest = value
    if (value > highest) highest = value
  }
  return lowest > highest ? [] : [lowest, highest]
}

// A figure between two others can be the widest: "444" takes more room than "777".
function widestDigit({ ctx }) {
  const widths = [..."0123456789"].map((digit) => ctx.measureText(digit).width)
  return widths.indexOf(Math.max(...widths))
}

// Of all the days, in view or not, so that the chart keeps its width under a zoom.
export function roomForNames({ chart }) {
  const lines = namedLines(chart)
  if (lines.length === 0) return 0

  const names = widest(chart, lines.flatMap(({ dataset: { name } }) => rowsOf(chart, name)))
  setFont(chart, REGULAR)
  const digit = widestDigit(chart)
  const figures = widest(chart, lines.flatMap(({ dataset }) => (
    longestAmounts(extremes(dataset.data)).map((value) => shortAmount(value, chart.scales.y, dataset).replace(/\d/g, digit))
  )))
  return { right: Math.ceil(BESIDE + Math.max(names, figures)) }
}

// The last day in view that has a value.
function endOf(chart, { dataset, index }) {
  const { scales: { x, y } } = chart
  const { controller } = chart.getDatasetMeta(index)
  const valueOn = (day) => controller.getParsed(day)?.y ?? null
  let day = Math.min(x.max, dataset.data.length - 1)
  while (day > x.min && valueOn(day) === null) day--
  const value = valueOn(day)
  if (value === null) return []

  return [{ dataset, value, rows: rowsOf(chart, dataset.name), x: x.getPixelForValue(day), y: y.getPixelForValue(value) }]
}

const middle = (ends) => ends.reduce((sum, { y }) => sum + y, 0) / ends.length
const heightOf = (ends) => ends.reduce((sum, { rows }) => sum + (rows.length + 1) * LINE + GAP, 0)

// Each at the height of its end, or as near to it as the others and the chart leave it.
function apart(ends, { top, bottom }) {
  const startOf = (group) => {
    const height = heightOf(group)
    return Math.max(top, Math.min(middle(group) - height / 2, bottom - height))
  }
  const overlap = (above, below) => startOf(below) < startOf(above) + heightOf(above)

  const groups = []
  for (const end of ends.sort((one, other) => one.y - other.y)) {
    let group = [end]
    while (groups.length > 0 && overlap(groups.at(-1), group)) group = [...groups.pop(), ...group]
    groups.push(group)
  }
  return groups.flatMap((group) => group.map((end, place) => (
    { ...end, at: startOf(group) + heightOf(group.slice(0, place)) + heightOf([end]) / 2 }
  )))
}

// To a name away from the end of its line: pushed by the others, or beside a line that ended early.
function drawTie(ctx, { dataset: { borderColor }, x, y, at }, right) {
  if (right - x <= MARK && Math.abs(at - y) <= MARK) return

  ctx.lineWidth = 1
  ctx.strokeStyle = borderColor
  ctx.beginPath()
  ctx.moveTo(x, y)
  ctx.lineTo(right + BESIDE - MARK, at)
  ctx.stroke()
}

function drawMark(ctx, { dataset: { borderColor, hollow }, x, y }, paperColor) {
  ctx.beginPath()
  ctx.arc(x, y, MARK, 0, Math.PI * 2)
  ctx.lineWidth = 2
  ctx.strokeStyle = borderColor
  ctx.fillStyle = hollow ? paperColor : borderColor
  ctx.fill()
  ctx.stroke()
}

// The legend of a chart whose lines have names: at the end of each its mark, its name and its last figure.
export const lineNames = {
  id: "lineNames",
  afterDatasetsDraw(chart, _args, { nameColor, figureColor, paperColor }) {
    const { ctx, chartArea, scales } = chart
    const left = chartArea.right + BESIDE

    ctx.save()
    ctx.textBaseline = "middle"
    const shown = namedLines(chart).filter(({ index }) => chart.isDatasetVisible(index))
    const ends = shown.flatMap((line) => endOf(chart, line))
    for (const end of apart(ends, chartArea)) {
      const { dataset, rows, value, at } = end
      const firstRow = at - rows.length * LINE / 2
      drawTie(ctx, end, chartArea.right)
      drawMark(ctx, end, paperColor)
      setFont(chart, BOLD)
      ctx.fillStyle = nameColor
      rows.forEach((row, place) => ctx.fillText(row, left, firstRow + place * LINE))
      setFont(chart, REGULAR)
      ctx.fillStyle = figureColor
      ctx.fillText(shortAmount(value, scales.y, dataset), left, firstRow + rows.length * LINE)
    }
    ctx.restore()
  }
}
