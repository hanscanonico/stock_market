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
    this.#keepRestoredChoices()
    this.#syncKind()
    this.#syncCompareKind()
    this.#syncRightType()
  }

  kindChanged() {
    this.savedPeriodValue = ""
    this.savedOutputValue = ""
    this.#syncKind()
  }

  compareKindChanged() {
    this.savedComparePeriodValue = ""
    this.savedCompareOutputValue = ""
    this.#syncCompareKind()
    this.#syncRightType()
  }

  rightTypeChanged() {
    this.#syncRightType()
  }

  // A page restored from Turbo's cache (Back button) arrives with the visitor's choices still selected.
  #keepRestoredChoices() {
    this.savedPeriodValue = this.periodSelectTarget.value || this.savedPeriodValue
    this.savedOutputValue = this.outputSelectTarget.value || this.savedOutputValue
    this.savedComparePeriodValue = this.comparePeriodSelectTarget.value || this.savedComparePeriodValue
    this.savedCompareOutputValue = this.compareOutputSelectTarget.value || this.savedCompareOutputValue
  }

  #registry() {
    if (!this._registry) {
      const source = this.hasRegistryTarget ? this.registryTarget : this.element.closest("[data-registry]")
      this._registry = JSON.parse(source.dataset.registry)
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

  // A select offers only these periods; a number input suggests them and takes any other.
  #populatePeriods(config, control, field, savedValue = "") {
    const periods = config?.periods || []
    field.hidden = periods.length === 0

    const list = control.list || control
    list.replaceChildren(...periods.map(period => new Option(period, period)))

    if (control.list) {
      control.required = periods.length > 0
      control.max = config?.max_period || ""
      control.value = periods.length === 0 ? "" : savedValue || config.default_period
    } else if (periods.map(String).includes(String(savedValue))) {
      control.value = savedValue
    }
  }

  // For single-output indicators the wrapper div stays hidden but the select still submits
  // its value (hidden div ≠ disabled); only a side not chosen is disabled, by #showSide.
  #populateOutputs(config, select, field, savedValue = "") {
    const outputs = config?.outputs || []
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
    // Forms without the radios pick a series by choosing something to compare with.
    const active = this.hasRightTypeRadioTarget
      ? this.rightTypeRadioTargets.find(r => r.checked)?.value || "threshold"
      : this.compareKindSelectTarget.value ? "series" : "threshold"
    this.#showSide(this.thresholdFieldTarget, active === "threshold")
    if (this.hasSeriesFieldTarget) this.#showSide(this.seriesFieldTarget, active === "series")
  }

  // Disabled as well as hidden, so the side not chosen is not submitted but keeps what was typed.
  #showSide(field, shown) {
    field.hidden = !shown
    field.querySelectorAll("input, select").forEach((control) => { control.disabled = !shown })
  }
}
