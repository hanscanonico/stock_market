import { Controller } from "@hotwired/stimulus"

// The same letters for "Écart" and "ecart", and an iPhone types a curly apostrophe.
const fold = (text) => text.normalize("NFD").replace(/[\p{M}'’]/gu, "").toLowerCase()

export default class extends Controller {
  static targets = ["dialog", "search", "list", "row", "group", "addBtn"]
  static values = { symbol: String }

  // Forward can show a copy of the page with the dialog open but not modal, and showModal() refuses an open dialog.
  connect() {
    this.close()
  }

  open() {
    this.dialogTarget.showModal()
    if (this.hasSearchTarget) this.searchTarget.value = ""
    this.#showAll()
    this.#syncDisabledState()
    this.searchTarget?.focus()
  }

  close() {
    this.dialogTarget.close()
  }

  backdropClose(event) {
    if (event.target === this.dialogTarget) this.close()
  }

  stopPropagation(event) {
    event.stopPropagation()
  }

  filter() {
    const q = fold(this.searchTarget.value.trim())
    this.rowTargets.forEach(row => {
      const name = fold(row.dataset.name || "")
      const abbr = row.dataset.abbr || ""
      row.hidden = q.length > 0 && !name.includes(q) && !abbr.includes(q)
    })
    this.groupTargets.forEach(group => {
      const anyVisible = Array.from(group.querySelectorAll("[data-indicator-picker-target='row']")).some(r => !r.hidden)
      group.hidden = !anyVisible
    })
  }

  // Called by turbo:submit-end on add forms
  submitEnd(event) {
    if (event.detail.success) {
      const kind = event.target.querySelector("[name='kind']")?.value
      if (kind) {
        const btn = this.addBtnTargets.find(b => b.dataset.kind === kind)
        if (btn) btn.disabled = true
      }
      this.close()
    }
  }

  #syncDisabledState() {
    this.addBtnTargets.forEach(btn => {
      btn.disabled = !!document.getElementById(`indicator_${btn.dataset.kind}`)
    })
  }

  #showAll() {
    this.rowTargets.forEach(r => r.hidden = false)
    this.groupTargets.forEach(g => g.hidden = false)
  }
}
