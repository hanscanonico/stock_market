import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["pill", "mainSelect", "comparisonSelect", "currencySelect", "assetInfo", "averagePrice"]
  static values = {
    assets: Array,
    currentCategory: { type: String, default: "all" },
    nativeCurrenciesLabel: { type: String, default: "—" },
    assetInfoUrl: String
  }

  connect() {
    this.filterAssets()
    this.loadAssetInfo()
  }

  filter(event) {
    event.preventDefault()
    const category = event.currentTarget.dataset.category

    // Update current category
    this.currentCategoryValue = category

    // Update pill active states
    this.pillTargets.forEach(pill => {
      if (pill.dataset.category === category) {
        pill.classList.add("category-pill-active")
      } else {
        pill.classList.remove("category-pill-active")
      }
    })

    // Rebuild both selects
    this.filterAssets()
  }

  mainAssetChanged() {
    this.rebuildComparisonSelect()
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

  filterAssets() {
    const filteredAssets = this.getFilteredAssets()
    this.rebuildMainSelect(filteredAssets)
    this.rebuildComparisonSelect(filteredAssets)
  }

  getFilteredAssets() {
    if (this.currentCategoryValue === "all") {
      return this.assetsValue
    }
    return this.assetsValue.filter(asset => asset.category === this.currentCategoryValue)
  }

  rebuildMainSelect(assets = null) {
    if (!this.hasMainSelectTarget) return

    const filteredAssets = assets || this.getFilteredAssets()
    const currentValue = this.mainSelectTarget.value
    const select = this.mainSelectTarget
    const blankText = select.querySelector('option[value=""]')?.text || ""

    // Clear existing options
    select.innerHTML = ""

    // Add blank option
    const blankOption = document.createElement("option")
    blankOption.value = ""
    blankOption.text = blankText
    select.appendChild(blankOption)

    // Add filtered asset options
    filteredAssets.forEach(asset => {
      const option = document.createElement("option")
      option.value = asset.symbol
      option.text = asset.name
      select.appendChild(option)
    })

    // Restore previous selection if it's in the filtered list
    const stillAvailable = filteredAssets.some(asset => asset.symbol === currentValue)
    if (stillAvailable) {
      select.value = currentValue
    } else {
      select.value = ""
    }
  }

  rebuildComparisonSelect(assets = null) {
    if (!this.hasComparisonSelectTarget) return

    const filteredAssets = assets || this.getFilteredAssets()
    const currentValue = this.comparisonSelectTarget.value
    const mainValue = this.hasMainSelectTarget ? this.mainSelectTarget.value : null
    const select = this.comparisonSelectTarget
    const blankText = select.querySelector('option[value=""]')?.text || ""

    // Clear existing options
    select.innerHTML = ""

    // Add blank option
    const blankOption = document.createElement("option")
    blankOption.value = ""
    blankOption.text = blankText
    select.appendChild(blankOption)

    // Add filtered asset options, excluding the main selection
    filteredAssets.forEach(asset => {
      if (asset.symbol !== mainValue) {
        const option = document.createElement("option")
        option.value = asset.symbol
        option.text = asset.name
        select.appendChild(option)
      }
    })

    // Restore previous selection if it's in the filtered list and not the main selection
    const stillAvailable = filteredAssets.some(asset => asset.symbol === currentValue && asset.symbol !== mainValue)
    if (stillAvailable) {
      select.value = currentValue
    } else {
      select.value = ""
    }
  }
}
