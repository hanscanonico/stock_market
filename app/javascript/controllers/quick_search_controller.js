import { Controller } from "@hotwired/stimulus"

const TYPING_PAUSE = 150

// The focus stays in the field, whose aria-activedescendant names the suggestion that Enter opens.
export default class extends Controller {
  static targets = ["field", "suggestions", "answer", "option", "status"]
  static values = { url: String }

  // The page that Back returns to can hold a list left open.
  connect() {
    this.close()
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  focus() {
    this.fieldTarget.focus()
  }

  type() {
    // The suggestions on screen answer an earlier text.
    this.highlight(null)
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.suggest(), TYPING_PAUSE)
  }

  suggest() {
    clearTimeout(this.timer)
    this.timer = null
    const q = this.fieldTarget.value.trim()
    if (!q) return this.close()

    this.suggestionsTarget.src = `${this.urlValue}?${new URLSearchParams({ q })}`
  }

  answerTargetConnected(answer) {
    this.statusTarget.textContent = answer.dataset.status
    this.suggestionsTarget.hidden = false
    this.fieldTarget.setAttribute("aria-expanded", String(this.hasOptionTarget))
    if (!this.timer) this.highlight(this.optionTargets[0])
    if (this.hurried === this.fieldTarget.value && !("guessed" in answer.dataset)) this.highlighted?.click()
    this.hurried = null
  }

  next() {
    if (this.suggestionsTarget.hidden) return this.suggest()

    this.move(1)
  }

  previous() {
    this.move(-1)
  }

  follow(event) {
    if (!this.highlighted) return

    event.preventDefault()
    this.highlighted.click()
  }

  // Enter came before the suggestions: the first one will do.
  hurry() {
    this.suggest()
    this.hurried = this.fieldTarget.value
  }

  dismiss(event) {
    // On a phone, the same key would also close the field.
    if (!this.suggestionsTarget.hidden) event.stopPropagation()
    this.close()
  }

  closeOutside({ target }) {
    if (!this.element.contains(target)) this.close()
  }

  close() {
    clearTimeout(this.timer)
    this.timer = this.hurried = null
    // Turbo drops a request still under way.
    this.suggestionsTarget.removeAttribute("src")
    this.suggestionsTarget.hidden = true
    this.fieldTarget.setAttribute("aria-expanded", "false")
    this.statusTarget.textContent = ""
    this.highlight(null)
  }

  // What was picked shows on this page: a phone's keyboard would stay in front of it.
  pick() {
    this.clear()
    if (matchMedia("(pointer: coarse)").matches) this.fieldTarget.blur()
  }

  // Turbo also caches the page for a frame that changes the address, and this field then stays on screen.
  leave() {
    if (Turbo.navigator.currentVisit?.willRender) this.clear()
  }

  clear() {
    this.fieldTarget.value = this.fieldTarget.defaultValue
    this.close()
  }

  get highlighted() {
    return this.optionTargets.find((option) => option.getAttribute("aria-selected") === "true")
  }

  move(step) {
    const options = this.suggestionsTarget.hidden ? [] : this.optionTargets
    const start = options.indexOf(this.highlighted)
    const index = start < 0 && step < 0 ? options.length - 1 : (start + step + options.length) % options.length
    if (options[index]) this.highlight(options[index])
  }

  highlight(option) {
    this.optionTargets.forEach((other) => other.setAttribute("aria-selected", String(other === option)))
    if (!option) return this.fieldTarget.removeAttribute("aria-activedescendant")

    this.fieldTarget.setAttribute("aria-activedescendant", option.id)
    option.scrollIntoView({ block: "nearest" })
  }
}
