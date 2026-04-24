import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { datasets: Array }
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
    if (this.datasetsValue.length > 0) {
      this.stockChartOutlet.addDatasets(this.datasetsValue)
    }
  }
}
