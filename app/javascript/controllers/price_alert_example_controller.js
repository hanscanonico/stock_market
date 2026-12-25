import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["chart", "slider", "price", "email"]
  static values = { levels: Array }

  // A browser that comes back to the page keeps the slider where it was left.
  connect() {
    this.show()
  }

  show() {
    const { min, step, valueAsNumber } = this.sliderTarget
    const [down, across, price, email] = this.levelsValue[Math.round((valueAsNumber - min) / step)]

    this.chartTarget.style.setProperty("--down", `${down}%`)
    this.chartTarget.style.setProperty("--across", `${across ?? 100}%`)
    this.chartTarget.classList.toggle("is-waiting", across === null)
    this.priceTarget.textContent = price
    this.emailTarget.textContent = email
    this.sliderTarget.setAttribute("aria-valuetext", `${price}, ${email}`)
  }
}
