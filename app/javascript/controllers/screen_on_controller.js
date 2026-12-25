import { Controller } from "@hotwired/stimulus"

// Goes from one page to the next, until the site is loaded again.
let wanted = false

// Keeps the device's screen on beside prices that move. A browser lets it go each time the tab is out of sight, and
// can turn it down, to save the battery for one.
export default class extends Controller {
  static values = { keep: String, release: String, refused: String }

  connect() {
    this.show()
    this.hold()
  }

  disconnect() {
    this.letGo()
  }

  async toggle() {
    wanted = !wanted
    this.refused = false
    if (wanted) {
      await this.hold()
    } else {
      this.letGo()
    }
    this.show()
  }

  async hold() {
    if (!wanted || this.lock || document.hidden) return

    try {
      const lock = await navigator.wakeLock.request("screen")
      if (!wanted || this.lock || !this.element.isConnected) return lock.release()

      this.lock = lock
      lock.addEventListener("release", () => this.released(lock))
    } catch {
      this.refused = wanted && !this.lock && !document.hidden
      if (this.refused) wanted = false
    }
    this.show()
  }

  letGo() {
    const { lock } = this
    this.lock = null
    lock?.release()
  }

  released(lock) {
    if (this.lock !== lock) return

    this.lock = null
    if (!document.hidden) wanted = false
    this.show()
  }

  show() {
    this.element.hidden = !("wakeLock" in navigator)
    this.element.textContent = this.label
  }

  get label() {
    if (this.refused) return this.refusedValue

    return wanted ? this.releaseValue : this.keepValue
  }
}
