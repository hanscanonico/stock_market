import { Controller } from "@hotwired/stimulus"

// Hidden strategy inputs are disabled too, so they don't submit.
export default class extends Controller {
  static targets = [
    "strategySelect", "paramGroup", "visibilityRadio", "horizonField", "horizonSelect"
  ]

  connect() {
    this.#syncStrategy()
    this.#syncVisibility()
  }

  strategyChanged() {
    this.#syncStrategy()
  }

  visibilityChanged() {
    this.#syncVisibility()
  }

  #syncStrategy() {
    const selected = this.strategySelectTarget.value
    this.paramGroupTargets.forEach((group) => {
      const active = group.dataset.strategy === selected
      group.hidden = !active
      group.querySelectorAll("input").forEach((input) => { input.disabled = !active })
    })
  }

  // The backtest form shares the strategy fields but has no visibility choice.
  #syncVisibility() {
    if (!this.hasHorizonFieldTarget) return
    const isPublic = this.visibilityRadioTargets.find((r) => r.checked)?.value === "1"
    this.horizonFieldTarget.hidden = !isPublic
    if (this.hasHorizonSelectTarget) this.horizonSelectTarget.disabled = !isPublic
  }
}
