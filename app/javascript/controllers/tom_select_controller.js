import { Controller } from "@hotwired/stimulus"

// In step with Assets::SearchNames.plain.
const plain = (text) =>
  text.trim().replace(/\s+/g, " ").toLowerCase().normalize("NFD").replace(/[\p{M}'’]/gu, "").replaceAll("-", ".")
    .replace(/^\^/, "")

// In step with Assets::QuickSearch#closeness. Assets as close as each other stay in the order of the list.
function closeness(query) {
  const typed = plain(query)
  const found = this.getScoreFunction(typed)

  return (option) => {
    if (!found(option)) return 0
    if (!option.value) return 1

    const names = `${option.text}|${option.aka ?? ""}`.split(/ \(|\)|\|/).map(plain)
    if (names.includes(typed)) return 5
    if (names.some((name) => name.startsWith(typed))) return 4
    return names.some((name) => name.includes(` ${typed}`)) ? 3 : 2
  }
}

export default class extends Controller {
  static values = { optionsUrl: String, maxItems: Number, removeLabel: String, noneFound: String }

  async connect() {
    this.clearStoredCopy()
    // The UMD bundle self-registers window.TomSelect and exports no default.
    await import("tom-select")
    if (this.tomSelect || !this.element.isConnected) return

    const focused = document.activeElement === this.element
    this.start()
    if (focused) this.tomSelect.focus()
  }

  start() {
    this.tomSelect = new window.TomSelect(this.element, {
      create: false,
      allowEmptyOption: true,
      hidePlaceholder: false,
      maxOptions: null,
      render: { no_results: () => this.noneFound() },
      searchField: ["text", "aka"],
      score: closeness,
      ...(this.element.multiple ? this.severalChoicesSettings : this.singleChoiceSettings),
      ...(this.hasOptionsUrlValue && this.loadOnFocusSettings)
    })
    this.tomSelect.hook("after", "refreshOptions", () => this.pointAtTheClosest())
    this.tomSelect.wrapper.addEventListener("keydown", (event) => this.catchUp(event), { capture: true })
    this.tomSelect.wrapper.addEventListener("focusout", () => this.forgetRefresh())
    this.keepNativeSelectNamed()
    this.describeInput()
  }

  disconnect() {
    this.abortController?.abort()
    this.optionsRequest = null
    const chosen = Array.from(this.element.selectedOptions)
    this.tomSelect?.destroy()
    this.tomSelect = null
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

  // A single choice is written beside the input, which stays empty: a screen reader would read the field alone.
  describeInput() {
    const { control, control_input: input } = this.tomSelect
    if (!this.element.multiple) control.id = `${input.id}-choice`
    const described = [this.element.getAttribute("aria-describedby"), control.id].filter(Boolean)
    if (described.length) input.setAttribute("aria-describedby", described.join(" "))
  }

  // Tom Select would point Enter at the asset already chosen, wherever it is among those found.
  pointAtTheClosest() {
    if (this.tomSelect.isOpen && this.tomSelect.inputValue()) {
      this.tomSelect.setActiveOption(this.tomSelect.selectable()[0])
    }
  }

  // The list follows what is typed with a delay, as drawing 780 assets on each key would take up to 0.3 s on a slow
  // phone. An Enter before it would take an asset of the former list.
  catchUp({ key }) {
    if (!this.tomSelect.refreshTimeout || !["Enter", "Escape"].includes(key)) return

    this.forgetRefresh()
    if (key === "Enter") this.tomSelect.refreshOptions()
  }

  // It would open again, and take the focus back, a list that the visitor has closed or left.
  forgetRefresh() {
    clearTimeout(this.tomSelect.refreshTimeout)
    this.tomSelect.refreshTimeout = null
  }

  noneFound() {
    const message = document.createElement("div")
    message.className = "no-results"
    message.textContent = this.noneFoundValue
    return message
  }

  // The choice is out of sight while its field is typed in: erasing there must not remove it.
  get singleChoiceSettings() {
    return { onDelete: () => false }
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
