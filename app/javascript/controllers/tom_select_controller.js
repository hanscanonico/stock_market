import { Controller } from "@hotwired/stimulus"
// The UMD bundle self-registers window.TomSelect and exports no default.
import "tom-select"

export default class extends Controller {
  static values = { optionsUrl: String, maxItems: Number, removeLabel: String }

  connect() {
    this.clearStoredCopy()
    this.tomSelect = new window.TomSelect(this.element, {
      create: false,
      allowEmptyOption: true,
      maxOptions: null,
      ...(this.element.multiple && this.severalChoicesSettings),
      ...(this.hasOptionsUrlValue && this.loadOnFocusSettings)
    })
    this.keepNativeSelectNamed()
    this.shareDescription()
  }

  disconnect() {
    this.abortController?.abort()
    this.optionsRequest = null
    const chosen = Array.from(this.element.selectedOptions)
    this.tomSelect?.destroy()
    this.choose(chosen)
  }

  // Back can show a copy of the page that Turbo made with Tom Select still in it, but without its listeners.
  clearStoredCopy() {
    const copy = this.element.nextElementSibling
    if (!copy?.matches(".ts-wrapper")) return

    const values = Array.from(copy.querySelectorAll(".item"), (item) => item.dataset.value)
    this.choose(Array.from(this.element.options).filter((option) => values.includes(option.value)))
    copy.remove()
    this.element.classList.remove("tomselected", "ts-hidden-accessible")
    this.element.removeAttribute("tabindex")
  }

  // destroy() puts back the options the page came with, without the choice or the option loaded for it.
  choose(chosen) {
    const values = chosen.map((option) => option.value)
    const present = Array.from(this.element.options, (option) => option.value)
    this.element.append(...chosen.filter((option) => !present.includes(option.value)))
    for (const option of this.element.options) option.selected = values.includes(option.value)
  }

  // Tom Select takes the label for its own input, but the browser still focuses this select if it is required and empty.
  keepNativeSelectNamed() {
    const [label] = this.tomSelect.control_input.labels
    if (label) this.element.setAttribute("aria-labelledby", label.id)
  }

  shareDescription() {
    const hint = this.element.getAttribute("aria-describedby")
    if (hint) this.tomSelect.control_input.setAttribute("aria-describedby", hint)
  }

  get severalChoicesSettings() {
    return {
      maxItems: this.maxItemsValue || null,
      clearAfterSelect: true,
      plugins: { remove_button: { title: this.removeLabelValue } }
    }
  }

  get loadOnFocusSettings() {
    return {
      // Throttling would also turn on Tom Select's own once-per-query memo, which blocks a retry.
      loadThrottle: null,
      load: (_query, callback) => this.loadOptions(callback),
      onFocus: () => this.tomSelect.load("")
    }
  }

  async loadOptions(callback) {
    this.optionsRequest ??= this.fetchOptions()
    try {
      const options = await this.optionsRequest
      // The whole list is now in the browser, so typed queries search it instead of refetching.
      this.tomSelect.settings.load = null
      callback(options)
    } catch (error) {
      if (error.name === "AbortError") return

      this.optionsRequest = null
      callback()
    }
  }

  async fetchOptions() {
    this.abortController = new AbortController()
    const response = await fetch(this.optionsUrlValue, { signal: this.abortController.signal })
    if (!response.ok) throw new Error(`Asset options failed with status ${response.status}`)

    return response.json()
  }
}
