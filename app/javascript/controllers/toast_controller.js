import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["message"]

  connect() {
    console.log("Toast controller connected")
    // Show the toast (it's being inserted fresh from Turbo Stream)
    this.show()
  }

  show() {
    console.log("Toast show() called")
    
    // Make sure it's visible
    this.element.classList.remove("toast-hidden")
    
    console.log("Toast should be visible now")

    // Auto-dismiss after 5 seconds
    clearTimeout(this.timeoutId)
    this.timeoutId = setTimeout(() => {
      console.log("Auto-dismissing toast")
      this.hide()
    }, 5000)
  }

  hide() {
    console.log("Toast hide() called")
    this.element.classList.add("toast-hidden")
    clearTimeout(this.timeoutId)
    
    // Remove the toast element after animation completes
    setTimeout(() => {
      this.element.remove()
    }, 300)
  }

  disconnect() {
    console.log("Toast controller disconnected")
    clearTimeout(this.timeoutId)
  }
}

