import { Controller } from "@hotwired/stimulus"

// Drag-and-drop reordering of the top-level asset-show blocks. Near-clone of
// pane_sort_controller, scoped to .asset-block[data-block-key]. Reorders the DOM
// instantly, then persists the new order asynchronously.
export default class extends Controller {
  static targets = ["handle"]
  static values = { reorderUrl: String }

  #draggedKey = null

  dragstart(event) {
    this.#draggedKey = event.currentTarget.dataset.key
    event.dataTransfer.effectAllowed = "move"
    event.dataTransfer.setData("text/plain", this.#draggedKey)
  }

  dragover(event) {
    event.preventDefault()
    event.dataTransfer.dropEffect = "move"
  }

  drop(event) {
    event.preventDefault()
    const targetKey = event.currentTarget.closest(".asset-block[data-block-key]")?.dataset.blockKey
    if (!this.#draggedKey || !targetKey || this.#draggedKey === targetKey) return

    const keys = this.#blockKeys()
    const from = keys.indexOf(this.#draggedKey)
    const to = keys.indexOf(targetKey)
    if (from === -1 || to === -1) return

    keys.splice(from, 1)
    keys.splice(to, 0, this.#draggedKey)

    this.#applyOrder(keys)
    this.#persist(keys)
  }

  dragend() {
    this.#draggedKey = null
  }

  #blockKeys() {
    return Array.from(this.element.querySelectorAll(".asset-block[data-block-key]"))
      .map(block => block.dataset.blockKey)
  }

  // Move blocks in the DOM to match the new order so the change is visible
  // immediately, before the save round-trips.
  #applyOrder(keys) {
    keys.forEach(key => {
      const block = this.element.querySelector(`.asset-block[data-block-key="${key}"]`)
      if (block) this.element.appendChild(block)
    })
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
