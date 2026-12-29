import { Controller } from "@hotwired/stimulus"

// Only a public agent plays in rounds, whose length its owner chooses.
export default class extends Controller {
  static targets = ["visibilityRadio", "horizonField", "horizonSelect"]

  connect() {
    this.visibilityChanged()
  }

  visibilityChanged() {
    const isPublic = this.visibilityRadioTargets.find((r) => r.checked)?.value === "1"
    this.horizonFieldTarget.hidden = !isPublic
    this.horizonSelectTarget.disabled = !isPublic
  }
}
