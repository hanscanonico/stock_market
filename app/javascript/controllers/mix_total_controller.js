import { Controller } from "@hotwired/stimulus"

// What the percentages of a mix add up to, as they are typed.
export default class extends Controller {
  static targets = ["percent", "total"]
  static values = { whole: String, short: String, over: String }

  connect() {
    this.add()
  }

  add() {
    const sum = this.percentTargets.reduce((total, field) => total + (field.valueAsNumber || 0), 0)
    const total = Math.round(sum * 100) / 100
    const text = total > 100 ? this.overValue : total < 100 ? this.shortValue : this.wholeValue

    this.totalTarget.textContent = text.replace("{total}", this.written(total)).replace("{left}", this.written(100 - total))
    this.totalTarget.classList.toggle("text-error", total > 100)
  }

  written(number) {
    return new Intl.NumberFormat(document.documentElement.lang, { maximumFractionDigits: 2 }).format(number)
  }
}
