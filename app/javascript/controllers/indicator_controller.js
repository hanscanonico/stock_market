import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { kind: String, paned: Boolean, datasets: Array }
  static outlets = ["stock-chart"]

  // Kept here: stockChartOutlet throws until the chart's own controller has loaded.
  #stockChart = null

  stockChartOutletConnected(stockChart) {
    this.#stockChart = stockChart
    this.#applyDatasets()
  }

  stockChartOutletDisconnected(stockChart) {
    this.#stockChart = null
    if (!this.panedValue) stockChart.removeIndicatorDatasets(this.kindValue)
  }

  datasetsValueChanged() {
    this.#applyDatasets()
  }

  #applyDatasets() {
    if (this.panedValue) {
      this.dispatch(`${this.kindValue}-datasets-changed`, {
        detail: { datasets: this.datasetsValue },
        target: window,
        cancelable: false
      })
    } else {
      this.#stockChart?.replaceIndicatorDatasets(this.kindValue, this.datasetsValue)
    }
  }
}
