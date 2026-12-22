import { Controller } from "@hotwired/stimulus"
// The UMD bundle self-registers window.TomSelect and exports no default.
import "tom-select"

export default class extends Controller {
  static values = { optionsUrl: String, maxItems: Number, removeLabel: String }

  connect() {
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
    this.tomSelect?.destroy()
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
