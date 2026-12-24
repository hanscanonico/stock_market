import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "kindSelect", "periodField", "periodInput", "outputField", "outputSelect",
    "rightTypeRadio", "thresholdField", "seriesField",
    "compareKindSelect", "comparePeriodField", "comparePeriodInput",
    "compareOutputField", "compareOutputSelect",
    "sessionField", "closesOnly", "rangeOnly",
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
    this.#syncSession()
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
    this.savedPeriodValue = this.periodInputTarget.value || this.savedPeriodValue
    this.savedOutputValue = this.outputSelectTarget.value || this.savedOutputValue
    this.savedComparePeriodValue = this.comparePeriodInputTarget.value || this.savedComparePeriodValue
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

    this.#populatePeriods(config, this.periodInputTarget, this.periodFieldTarget, this.savedPeriodValue)
    this.#populateOutputs(config, this.outputSelectTarget, this.outputFieldTarget, this.savedOutputValue)
  }

  #syncCompareKind() {
    const kind = this.compareKindSelectTarget.value
    const config = kind === "price" ? null : this.#registry()[kind]

    this.#populatePeriods(config, this.comparePeriodInputTarget, this.comparePeriodFieldTarget, this.savedComparePeriodValue)
    this.#populateOutputs(config, this.compareOutputSelectTarget, this.compareOutputFieldTarget, this.savedCompareOutputValue)
  }

  // The usual periods are suggestions: the field takes any the indicator can be computed for.
  #populatePeriods(config, input, field, savedValue = "") {
    const periods = config?.periods || []
    const taken = periods.length > 0
    field.hidden = !taken

    input.list.replaceChildren(...periods.map(period => new Option(period, period)))
    input.required = taken
    input.max = config?.max_period || ""
    input.value = taken ? savedValue || config.default_period : ""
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
    this.#syncSession()
  }

  // The check during the session is offered to indicators that can read a day in progress.
  #syncSession() {
    if (!this.hasSessionFieldTarget) return

    const configs = [this.kindSelectTarget, this.compareKindSelectTarget]
      .filter(({ value, disabled }) => value && value !== "price" && !disabled)
      .map(({ value }) => this.#registry()[value])
    const offered = configs.every(config => config.reads_days_in_progress)
    this.#showSide(this.sessionFieldTarget, offered)
    this.closesOnlyTarget.hidden = offered
    this.rangeOnlyTarget.hidden = !configs.some(config => config.needs_range)
  }

  // Disabled as well as hidden, so the side not chosen is not submitted but keeps what was typed.
  #showSide(field, shown) {
    field.hidden = !shown
    field.querySelectorAll("input, select").forEach((control) => { control.disabled = !shown })
  }
}
