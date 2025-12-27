import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["message"]

  connect() {
    console.log("Toast controller connected")
    // Ensure toaster is hidden initially
    this.element.classList.add("toast-hidden")
  }

  show(message, type = "success") {
    console.log(`Toast show() called: ${type} - ${message}`)
    
    if (this.hasMessageTarget) {
      this.messageTarget.textContent = message
    } else {
      this.element.textContent = message
    }

    // Set type class
    this.element.className = `toast toast-${type}`
    this.element.classList.remove("toast-hidden")
    
    console.log("Toast should be visible now")

    // Auto-dismiss after 10 seconds
    clearTimeout(this.timeoutId)
    this.timeoutId = setTimeout(() => {
      console.log("Auto-dismissing toast")
      this.hide()
    }, 10000)
  }

  hide() {
    console.log("Toast hide() called")
    this.element.classList.add("toast-hidden")
    clearTimeout(this.timeoutId)
  }

  disconnect() {
    console.log("Toast controller disconnected")
    clearTimeout(this.timeoutId)
  }
}

