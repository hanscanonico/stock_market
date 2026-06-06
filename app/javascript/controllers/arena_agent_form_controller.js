import { Controller } from "@hotwired/stimulus"

// Shows the param inputs for the selected strategy (and disables the rest so
// they don't submit), and reveals the leaderboard-horizon select only when the
// agent is public. Pure show/hide — no DOM construction.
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

  #syncVisibility() {
    const isPublic = this.visibilityRadioTargets.find((r) => r.checked)?.value === "1"
    this.horizonFieldTarget.hidden = !isPublic
    if (this.hasHorizonSelectTarget) this.horizonSelectTarget.disabled = !isPublic
  }
}
