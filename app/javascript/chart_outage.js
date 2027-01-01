// A dataset's `outage` is the places of its first and last days without a value: Arena::LineChart.across gives it.
const across = ([first, last], { p0DataIndex, p1DataIndex }) => p1DataIndex >= first && p0DataIndex <= last

export function dotOutages({ datasets }) {
  for (const dataset of datasets) {
    const { outage } = dataset
    if (!outage) continue

    dataset.segment = {
      borderDash: (part) => across(outage, part) ? [1.5, 5] : undefined,
      borderWidth: (part) => across(outage, part) ? 1.5 : undefined
    }
  }
}
