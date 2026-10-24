// The UMD bundle self-registers window.Chart on import, so a resolved import alone doesn't prove it's
// there. Silent: callers warn with their own context.
export async function loadChartJs() {
  try {
    await import("chart.js")
  } catch {
    return false
  }
  return typeof window.Chart !== "undefined"
}
