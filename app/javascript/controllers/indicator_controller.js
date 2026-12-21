import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { kind: String, paned: Boolean, datasets: Array }
  static outlets = ["stock-chart"]

  stockChartOutletConnected() {
    this.#applyDatasets()
  }

  stockChartOutletDisconnected(stockChart) {
    if (!this.panedValue) stockChart.removeIndicatorDatasets(this.kindValue)
  }

  datasetsValueChanged() {
    this.#applyDatasets()
  }

  #applyDatasets() {
    if (this.panedValue) {
      this.dispatch(`${this.kindValue}-datasets-changed`, {
        detail: { datasets: this.datasetsValue },
        target: document.body,
        bubbles: true,
        cancelable: false
      })
    } else if (this.hasStockChartOutlet) {
      this.stockChartOutlet.replaceIndicatorDatasets(this.kindValue, this.datasetsValue)
    }
  }
}
