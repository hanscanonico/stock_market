import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["pane"]
  static values = { reorderUrl: String }

  #dragged = null

  dragstart(event) {
    this.#dragged = this.paneTargets.find(pane => pane.contains(event.currentTarget))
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
    if (!this.#dragged || target === this.#dragged) return
    event.preventDefault()

    const movingDown = this.#dragged.compareDocumentPosition(target) & Node.DOCUMENT_POSITION_FOLLOWING
    movingDown ? target.after(this.#dragged) : target.before(this.#dragged)
    this.#persist(this.paneTargets.map(pane => pane.dataset.paneKind))
  }

  dragend() {
    this.#dragged = null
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
