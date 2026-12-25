import { Controller } from "@hotwired/stimulus"

// Hands an indicator's series to what draws them: the price chart, or the indicator's own pane.
export default class extends Controller {
  static values = { kind: String, datasets: Array }
  static outlets = ["stock-chart", "paned-indicator-chart"]

  // Kept here: an outlet throws until its own controller has loaded.
  #chart = null

  stockChartOutletConnected(stockChart) {
    this.#drawOn(stockChart)
  }

  stockChartOutletDisconnected(stockChart) {
    this.#chart = null
    stockChart.removeIndicatorDatasets(this.kindValue)
  }

  panedIndicatorChartOutletConnected(pane) {
    this.#drawOn(pane)
  }

  datasetsValueChanged() {
    this.#chart?.replaceIndicatorDatasets(this.kindValue, this.datasetsValue)
  }

  #drawOn(chart) {
    this.#chart = chart
    this.datasetsValueChanged()
  }
}
