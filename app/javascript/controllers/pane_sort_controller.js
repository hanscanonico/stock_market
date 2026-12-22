import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { reorderUrl: String }

  #dragged = null

  dragstart(event) {
    this.#dragged = event.currentTarget.closest(".indicator-pane")
    event.dataTransfer.effectAllowed = "move"
    event.dataTransfer.setData("text/plain", this.#dragged.dataset.paneKind)
  }

  dragover(event) {
    if (!this.#dragged) return
    event.preventDefault()
    event.dataTransfer.dropEffect = "move"
  }

  drop(event) {
    const target = event.currentTarget
    if (!this.#dragged || target === this.#dragged || target.hidden) return
    event.preventDefault()

    const movingDown = this.#dragged.compareDocumentPosition(target) & Node.DOCUMENT_POSITION_FOLLOWING
    movingDown ? target.after(this.#dragged) : target.before(this.#dragged)
    this.#persist(this.#visibleKinds())
  }

  dragend() {
    this.#dragged = null
  }

  #visibleKinds() {
    return Array.from(this.element.querySelectorAll(".indicator-pane:not([hidden])"))
      .map(pane => pane.dataset.paneKind)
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
