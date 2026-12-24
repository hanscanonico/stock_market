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

  rememberChoices() {
    this.choices = this.selects.map((select) => select.value)
  }

  // A new list can leave the chosen asset out, and the browser says nothing of a choice that goes with its select.
  announceLostChoices() {
    this.selects.forEach((select, index) => {
      if (this.choices && select.value !== this.choices[index]) select.dispatchEvent(new Event("change", { bubbles: true }))
    })
  }

  get selects() {
    return [...this.mainSelectTargets, ...this.comparisonSelectTargets]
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
