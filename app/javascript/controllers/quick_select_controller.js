import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["link"]
  static values = {
    formSelector: { type: String, default: ".simulation-form" }
  }

  connect() {
    this.linkTargets.forEach(link => {
      link.addEventListener("click", this.handleClick.bind(this))
    })
  }

  handleClick(event) {
    event.preventDefault()
    
    const link = event.currentTarget
    const form = document.querySelector(this.formSelectorValue)
    
    if (!form) return

    const url = new URL(link.href, window.location.origin)
    const startDate = url.searchParams.get("start_date")
    const endDate = url.searchParams.get("end_date")

    // Just fill in the date fields, don't submit
    const startDateField = form.querySelector('[name="start_date"]')
    const endDateField = form.querySelector('[name="end_date"]')

    if (startDateField) {
      startDateField.value = startDate || ""
    }
    if (endDateField) {
      endDateField.value = endDate || ""
    }
  }
}

