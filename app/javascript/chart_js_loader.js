// Resolves to whether window.Chart is usable. The UMD bundle self-registers the
// global on import, so a resolved import alone doesn't prove it's there.
// Callers warn with their own context; this stays silent.
export async function loadChartJs() {
  try {
    await import("chart.js")
  } catch {
    return false
  }
  return typeof window.Chart !== "undefined"
}
