import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { smaDatasets: Array, emaDatasets: Array }
  static outlets = ["stock-chart"]

  stockChartOutletConnected() {
    this.#applyAllDatasets()
  }

  smaDatasetsValueChanged() {
    if (this.hasStockChartOutlet) {
      this.stockChartOutlet.replaceIndicatorDatasets('SMA', this.smaDatasetsValue)
    }
  }

  emaDatasetsValueChanged() {
    if (this.hasStockChartOutlet) {
      this.stockChartOutlet.replaceIndicatorDatasets('EMA', this.emaDatasetsValue)
    }
  }

  #applyAllDatasets() {
    this.stockChartOutlet.replaceIndicatorDatasets('SMA', this.smaDatasetsValue)
    this.stockChartOutlet.replaceIndicatorDatasets('EMA', this.emaDatasetsValue)
  }
}
