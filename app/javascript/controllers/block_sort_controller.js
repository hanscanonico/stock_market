import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { reorderUrl: String }

  #dragged = null

  dragstart(event) {
    this.#dragged = event.currentTarget.closest(".asset-block")
    event.dataTransfer.effectAllowed = "move"
    event.dataTransfer.setData("text/plain", this.#dragged.dataset.blockKey)
  }

  dragover(event) {
    event.preventDefault()
    event.dataTransfer.dropEffect = "move"
  }

  drop(event) {
    event.preventDefault()
    const target = event.currentTarget.closest(".asset-block")
    if (!this.#dragged || target === this.#dragged) return

    // Only the dragged block may move: a chart taken out of the page and put back is drawn again, unzoomed.
    const movingDown = this.#dragged.compareDocumentPosition(target) & Node.DOCUMENT_POSITION_FOLLOWING
    movingDown ? target.after(this.#dragged) : target.before(this.#dragged)
    this.#persist(this.#blockKeys())
  }

  dragend() {
    this.#dragged = null
  }

  #blockKeys() {
    return Array.from(this.element.querySelectorAll(".asset-block"))
      .map(block => block.dataset.blockKey)
  }

  #persist(positions) {
    fetch(this.reorderUrlValue, {
      method: "PATCH",
      headers: {
        "X-CSRF-Token": document.querySelector("meta[name='csrf-token']")?.content,
        "Content-Type": "application/json"
      },
      body: JSON.stringify({ positions })
    })
  }
}
