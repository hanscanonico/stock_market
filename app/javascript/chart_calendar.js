// The dates of a chart, whose labels are ISO days.

export const DAY = 24 * 60 * 60 * 1000
const MOST_MARKS = 14
const GAP = 8

export const year = (day) => Number(day.slice(0, 4))
export const month = (day) => year(day) * 12 + Number(day.slice(5, 7)) - 1
export const week = (day) => Math.floor((Date.parse(day) / DAY + 3) / 7) // day 0 was a Thursday

// The ways to cut a calendar: how many days a part lasts, and the pixels that each of its marks needs.
const PARTS = [
  ...[
    { days: 1, of: (day) => day },
    { days: 2, of: (_day, i) => Math.floor(i / 2), longest: 14 },
    { days: 7, of: week },
    { days: 14, of: (day) => Math.floor(week(day) / 2), longest: 120 }
  ].map((part) => ({ ...part, room: 50, named: dayAndMonth })),
  ...[1, 2, 3, 6].map((months) => (
    { days: 30.4 * months, of: (day) => Math.floor(month(day) / months), room: 46, named: monthOrYear }
  )),
  ...[1, 2, 5, 10, 20, 50].map((years) => (
    { days: 365 * years, of: (day) => Math.floor(year(day) / years), room: 46, named: onlyYear }
  ))
]

// The first session of each part in view, for the shortest parts whose marks don't touch.
export function calendarMarks(days, { min, max, width }, widthOf) {
  const span = (Date.parse(days[max]) - Date.parse(days[min])) / DAY
  const part = PARTS.find(({ days: length, room, longest = Infinity }) => (
    span <= longest && Math.min(span / length, max - min) * Math.max(room, width / MOST_MARKS) <= width
  ))
  if (!part) return []

  const marks = []
  let marked = days[min - 1] ?? dayBefore(days[0], part)
  let previous = part.of(marked, min - 1)
  for (let i = min; i <= max; i++) {
    const current = part.of(days[i], i)
    if (current !== previous) {
      marks.push({ value: i, ...part.named(days[i], marked) })
      marked = days[i]
    }
    previous = current
  }
  if (part.named !== onlyYear) tellYear(marks, days)
  return apart(marks, width / (max - min), widthOf)
}

export const fullDate = (day) => written(day, { weekday: "short", day: "numeric", month: "short", year: "numeric" })

export const fullDates = (first, last) => (
  first === last ? fullDate(first) : written(first, { dateStyle: "medium" }, last)
)

// Whether the first day opens a year depends on sessions the chart doesn't have: January 3 can, December 20 can't.
function dayBefore(day, part) {
  return new Date(Date.parse(day) - (part.days > 7 ? 4 : 1) * DAY).toISOString().slice(0, 10)
}

function dayAndMonth(day, marked) {
  const newYear = year(day) !== year(marked)
  const name = written(day, { day: "numeric", month: "short" })
  return { lines: newYear ? [name, year(day)] : [name], newYear }
}

function monthOrYear(day, marked) {
  const newYear = year(day) !== year(marked)
  return { lines: [newYear ? year(day) : written(day, { month: "short" })], newYear }
}

function onlyYear(day) {
  return { lines: [year(day)] }
}

// A view without a new year has its year under the first mark.
function tellYear(marks, days) {
  if (marks.length && !marks.some(({ newYear }) => newYear)) marks[0].lines.push(year(days[marks[0].value]))
}

// A long time without prices brings marks together. Of two that would touch, the one of a new year stays, or the first.
function apart(marks, pixelsPerDay, widthOf) {
  const kept = []
  marks.forEach((mark) => {
    const last = kept.at(-1)
    const needed = last && (widthOf(last.lines) + widthOf(mark.lines)) / 2 + GAP
    const touches = last && (mark.value - last.value) * pixelsPerDay < needed
    if (touches && (last.newYear || !mark.newYear)) return

    if (touches) kept.pop()
    kept.push(mark)
  })
  return kept
}

function written(day, options, last) {
  const { lang } = document.documentElement
  const format = new Intl.DateTimeFormat(lang, { ...options, timeZone: "UTC" })
  const text = last ? format.formatRange(Date.parse(day), Date.parse(last)) : format.format(Date.parse(day))
  return lang === "fr" ? text.replace(/\b1(?=[ –])/g, "1er") : text // as in french_dates.rb
}
