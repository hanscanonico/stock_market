import { Controller } from "@hotwired/stimulus"

const SIZE = { width: 340, height: 310 }

// Keeps a copy of the price in a small window above the other programs, as long as its page stays open.
export default class extends Controller {
  static targets = ["button", "price"]

  buttonTargetConnected(button) {
    button.hidden = !window.documentPictureInPicture
  }

  disconnect() {
    this.window?.close()
  }

  async open() {
    this.window = await window.documentPictureInPicture.requestWindow(SIZE)
    this.dress(this.window.document)
    this.copy(this.window.document)

    const refreshes = new MutationObserver(() => this.copy(this.window.document))
    refreshes.observe(this.priceTarget, { attributes: true, characterData: true, childList: true, subtree: true })
    this.window.addEventListener("pagehide", () => refreshes.disconnect())
  }

  dress(page) {
    page.documentElement.lang = document.documentElement.lang
    page.title = document.title
    page.body.className = "floating-price"
    page.head.append(...Array.from(document.querySelectorAll("link[rel=stylesheet]"), (sheet) => sheet.cloneNode()))
  }

  copy(page) {
    page.body.replaceChildren(this.priceTarget.cloneNode(true))
  }
}
