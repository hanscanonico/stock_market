import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "kindSelect", "periodField", "periodSelect", "outputField", "outputSelect",
    "rightTypeRadio", "thresholdField", "seriesField",
    "compareKindSelect", "comparePeriodField", "comparePeriodSelect",
    "compareOutputField", "compareOutputSelect",
    "registry"
  ]

  static values = {
    savedPeriod:        String,
    savedOutput:        String,
    savedComparePeriod: String,
    savedCompareOutput: String
  }

  connect() {
    this.#syncKind()
    this.#syncCompareKind()
    this.#syncRightType()
    // Re-sync after any turbo frame inside the form finishes loading
    // (the asset picker frame load can trigger a controller reconnect)
    this.element.addEventListener("turbo:frame-load", this.#onFrameLoad)
  }

  disconnect() {
    this.element.removeEventListener("turbo:frame-load", this.#onFrameLoad)
  }

  #onFrameLoad = () => {
    this.#syncKind()
    this.#syncCompareKind()
    this.#syncRightType()
  }

  kindChanged() {
    // Clear saved values when the user picks a different indicator
    this.savedPeriodValue = ""
    this.savedOutputValue = ""
    this.#syncKind()
  }

  compareKindChanged() {
    this.savedComparePeriodValue = ""
    this.savedCompareOutputValue = ""
    this.#syncCompareKind()
  }

  rightTypeChanged() {
    this.#syncRightType()
  }

  #registry() {
    if (!this._registry) {
      this._registry = JSON.parse(this.registryTarget.dataset.registry)
    }
    return this._registry
  }

  #syncKind() {
    const kind = this.kindSelectTarget.value
    const config = this.#registry()[kind]

    this.#populatePeriods(config, this.periodSelectTarget, this.periodFieldTarget, this.savedPeriodValue)
    this.#populateOutputs(config, this.outputSelectTarget, this.outputFieldTarget, this.savedOutputValue)
  }

  #syncCompareKind() {
    const kind = this.compareKindSelectTarget.value
    const config = kind === "price" ? null : this.#registry()[kind]

    this.#populatePeriods(config, this.comparePeriodSelectTarget, this.comparePeriodFieldTarget, this.savedComparePeriodValue)
    this.#populateOutputs(config, this.compareOutputSelectTarget, this.compareOutputFieldTarget, this.savedCompareOutputValue)
  }

  #populatePeriods(config, select, field, savedValue = "") {
    const periods = config?.periods || []
    field.hidden = periods.length === 0

    select.replaceChildren()
    periods.forEach(p => {
      const opt = document.createElement("option")
      opt.value = p
      opt.textContent = p
      select.appendChild(opt)
    })

    if (savedValue && periods.map(String).includes(String(savedValue))) {
      select.value = savedValue
    }
  }

  // Populates the output select. For single-output indicators the wrapper div
  // stays hidden but the select still submits its value (hidden div ≠ disabled).
  #populateOutputs(config, select, field, savedValue = "") {
    const outputs = config?.outputs || []
    // Show the picker only when the user has a real choice (>1 output)
    field.hidden = outputs.length <= 1

    select.replaceChildren()
    outputs.forEach(([label, value]) => {
      const opt = document.createElement("option")
      opt.value = value
      opt.textContent = label
      select.appendChild(opt)
    })

    const target = savedValue || (outputs.length >= 1 ? outputs[0][1] : "")
    if (target) select.value = target
  }

  #syncRightType() {
    const active = this.rightTypeRadioTargets.find(r => r.checked)?.value || "threshold"
    this.thresholdFieldTarget.hidden = active !== "threshold"
    this.seriesFieldTarget.hidden    = active !== "series"
  }
}
