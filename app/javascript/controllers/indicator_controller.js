import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { kind: String, datasets: Array }
  static outlets = ["stock-chart"]

  stockChartOutletConnected() {
    this.#applyDatasets()
  }

  datasetsValueChanged() {
    if (this.hasStockChartOutlet) {
      this.#applyDatasets()
    }
  }

  #applyDatasets() {
    this.stockChartOutlet.replaceIndicatorDatasets(this.kindValue.toUpperCase(), this.datasetsValue)
  }
}
