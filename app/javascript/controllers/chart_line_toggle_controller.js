import { Controller } from "@hotwired/stimulus"

// A button that draws one line of the chart it names, or takes it off again.
export default class extends Controller {
  static outlets = ["stock-chart"]
  static values = { line: String }

  toggle() {
    const pressed = !this.#pressed
    this.element.setAttribute("aria-pressed", pressed)
    this.element.classList.toggle("active", pressed)
    this.#draw()
  }

  // The chart may come after the button was pressed.
  stockChartOutletConnected() {
    this.#draw()
  }

  get #pressed() {
    return this.element.getAttribute("aria-pressed") === "true"
  }

  #draw() {
    if (this.hasStockChartOutlet) this.stockChartOutlet.showLine(this.lineValue, this.#pressed)
  }
}
