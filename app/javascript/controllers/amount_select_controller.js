import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "button"]

  connect() {
    this.updateActiveState()
  }

  selectAmount(event) {
    event.preventDefault()
    const amount = event.currentTarget.dataset.amount
    this.inputTarget.value = amount
    this.updateActiveState()
  }

  updateActiveState() {
    const currentValue = parseFloat(this.inputTarget.value) || 0
    
    this.buttonTargets.forEach(button => {
      const buttonAmount = parseFloat(button.dataset.amount) || 0
      if (buttonAmount === currentValue) {
        button.classList.add("active")
      } else {
        button.classList.remove("active")
      }
    })
  }

  handleInputChange() {
    this.updateActiveState()
  }
}

