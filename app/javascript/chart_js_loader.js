import { styleCharts } from "chart_style"

let styled = false

// The UMD bundle self-registers window.Chart on import, so a resolved import alone doesn't prove it's
// there. Silent: callers warn with their own context.
export async function loadChartJs() {
  try {
    await import("chart.js")
  } catch {
    return false
  }
  if (typeof window.Chart === "undefined") return false

  if (!styled) {
    styled = true
    styleCharts(window.Chart)
    redrawInSiteFont(window.Chart)
  }
  return true
}

// A canvas keeps the font it was drawn with, even once the right one has come.
function redrawInSiteFont({ defaults, instances }) {
  const font = `12px ${defaults.font.family}`
  if (document.fonts.check(font)) return

  document.fonts.load(font).then(() => Object.values(instances).forEach((chart) => chart.update()), () => {})
}
