import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  // Turbo can bring back a copy of the page made while the button said "Copied!".
  connect() {
    this.#forget()
  }

  // A phone has its own menu, with the apps that its owner sends links through.
  async share() {
    const url = window.location.href
    if (navigator.share && matchMedia("(pointer: coarse)").matches) {
      try {
        return await navigator.share({ title: document.title, url })
      } catch (error) {
        // Closed without a choice, or already open.
        if (["AbortError", "InvalidStateError"].includes(error.name)) return
      }
    }
    await navigator.clipboard.writeText(url)
    this.#sayCopied()
  }

  #sayCopied() {
    clearTimeout(this.timer)
    this.element.classList.add("is-copied")
    this.timer = setTimeout(() => this.#forget(), 2000)
  }

  #forget() {
    this.element.classList.remove("is-copied")
  }
}
