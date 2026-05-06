import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { kind: String, abbr: String, paned: Boolean, datasets: Array }
  static outlets = ["stock-chart"]

  stockChartOutletConnected() {
    this.#applyDatasets()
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
      this.stockChartOutlet.replaceIndicatorDatasets(this.abbrValue, this.datasetsValue)
    }
  }
}
