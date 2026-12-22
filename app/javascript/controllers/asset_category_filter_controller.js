import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["pill", "mainSelect", "comparisonSelect", "currencySelect", "selectFrame"]
  static values = {
    nativeCurrenciesLabel: { type: String, default: "—" },
    optionsUrl: String,
    currency: String
  }

  filter(event) {
    event.preventDefault()
    const category = event.currentTarget.dataset.category

    this.pillTargets.forEach(pill => {
      pill.classList.toggle("category-pill-active", pill.dataset.category === category)
    })

    this.reloadSelectFrame(category)
  }

  reloadSelectFrame(category) {
    if (!this.hasSelectFrameTarget || !this.hasOptionsUrlValue) return

    const url = new URL(this.optionsUrlValue, window.location.origin)
    url.searchParams.set("category", category)
    if (this.hasMainSelectTarget) {
      url.searchParams.set("selected", this.mainSelectTarget.value)
    }
    if (this.hasComparisonSelectTarget) {
      url.searchParams.set("comparison_selected", this.comparisonSelectTarget.value)
    }
    this.selectFrameTarget.src = url.toString()
  }

  comparisonChanged() {
    if (!this.hasCurrencySelectTarget) return

    const hasComparison = this.comparisonSelectTarget.value !== ""
    const select = this.currencySelectTarget
    const blankOption = select.querySelector('option[value=""]')

    if (hasComparison) {
      if (!blankOption) {
        const option = document.createElement("option")
        option.value = ""
        option.text = this.nativeCurrenciesLabelValue
        select.insertBefore(option, select.firstChild)
      }
      select.value = ""
    } else {
      if (blankOption) blankOption.remove()
      select.value = this.currencyValue
    }
  }
}
