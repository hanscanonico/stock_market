import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { datasets: Array }
  static outlets = ["stock-chart"]

  stockChartOutletConnected() {
    if (this.datasetsValue.length > 0) {
      this.stockChartOutlet.addDatasets(this.datasetsValue)
    }
  }
}
