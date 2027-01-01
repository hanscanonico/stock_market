import { Controller } from "@hotwired/stimulus"
import { announce } from "announce"

export default class extends Controller {
  static values = { copied: String, text: String, url: String }

  // Turbo can bring back a copy of the page made while the button said "Copied!".
  connect() {
    this.#forget()
  }

  // A phone has its own menu, with the apps that its owner sends links through.
  async share() {
    const url = this.urlValue || window.location.href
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

  async copy() {
    await navigator.clipboard.writeText(this.textValue)
    this.#sayCopied()
  }

  #sayCopied() {
    clearTimeout(this.timer)
    this.element.classList.add("is-copied")
    announce(this.copiedValue)
    this.timer = setTimeout(() => this.#forget(), 2000)
  }

  #forget() {
    this.element.classList.remove("is-copied")
  }
}
