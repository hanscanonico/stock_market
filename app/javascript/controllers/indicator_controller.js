import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { kind: String, datasets: Array }
  static outlets = ["stock-chart"]

  stockChartOutletConnected() {
    this.#applyDatasets()
  }

  datasetsValueChanged() {
    this.#applyDatasets()
  }

  #applyDatasets() {
    if (this.kindValue === "rsi") {
      this.dispatch("datasets-changed", {
        detail: { datasets: this.datasetsValue },
        target: document.body,
        bubbles: true,
        cancelable: false
      })
    } else if (this.hasStockChartOutlet) {
      this.stockChartOutlet.replaceIndicatorDatasets(this.kindValue.toUpperCase(), this.datasetsValue)
    }
  }
}
