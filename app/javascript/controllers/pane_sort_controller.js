import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["handle"]
  static values = { reorderUrl: String }

  #draggedKind = null

  dragstart(event) {
    this.#draggedKind = event.currentTarget.dataset.kind
    event.dataTransfer.effectAllowed = "move"
    event.dataTransfer.setData("text/plain", this.#draggedKind)
  }

  dragover(event) {
    event.preventDefault()
    event.dataTransfer.dropEffect = "move"
  }

  drop(event) {
    event.preventDefault()
    const targetKind = event.currentTarget.dataset.kind
    if (!this.#draggedKind || this.#draggedKind === targetKind) return

    const panes = Array.from(document.querySelectorAll(".indicator-pane[data-pane-kind]"))
      .filter(p => !p.hidden)
      .map(p => p.dataset.paneKind)

    const from = panes.indexOf(this.#draggedKind)
    const to   = panes.indexOf(targetKind)
    if (from === -1 || to === -1) return

    panes.splice(from, 1)
    panes.splice(to, 0, this.#draggedKind)

    this.#reorder(panes)
  }

  dragend() {
    this.#draggedKind = null
  }

  #reorder(positions) {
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
