import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["pill", "mainSelect", "comparisonSelect", "currencySelect", "assetInfo", "averagePrice", "selectFrame"]
  static values = {
    currentCategory: { type: String, default: "all" },
    nativeCurrenciesLabel: { type: String, default: "—" },
    assetInfoUrl: String,
    optionsUrl: String
  }

  connect() {
    this.loadAssetInfo()
  }

  filter(event) {
    event.preventDefault()
    const category = event.currentTarget.dataset.category

    this.currentCategoryValue = category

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

  mainAssetChanged() {
    this.loadAssetInfo()
  }

  loadAssetInfo() {
    if (!this.hasAssetInfoTarget || !this.hasAssetInfoUrlValue) return

    const symbol = this.hasMainSelectTarget ? this.mainSelectTarget.value : ""
    if (symbol) {
      this.assetInfoTarget.src = `${this.assetInfoUrlValue}?symbol=${encodeURIComponent(symbol)}`
    } else {
      this.assetInfoTarget.removeAttribute("src")
      this.assetInfoTarget.innerHTML = ""
    }
  }

  prefillAveragePrice() {
    if (!this.hasAveragePriceTarget || this.averagePriceTarget.value) return

    const price = this.assetInfoTarget.dataset.defaultPrice
    if (price) this.averagePriceTarget.value = price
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
      if (select.options.length > 0) select.selectedIndex = 0
    }
  }
}
