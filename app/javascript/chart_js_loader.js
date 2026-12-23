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
  return true
}
