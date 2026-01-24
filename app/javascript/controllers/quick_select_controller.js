import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    formSelector: { type: String, default: ".simulation-form" }
  }

  select(event) {
    event.preventDefault()
    
    const url = new URL(event.currentTarget.href, window.location.origin)
    const form = document.querySelector(this.formSelectorValue)
    
    if (!form) return

    const startDate = url.searchParams.get("start_date")
    const endDate = url.searchParams.get("end_date")

    // Fill in the date fields without submitting
    const startDateField = form.querySelector('[name="start_date"]')
    const endDateField = form.querySelector('[name="end_date"]')

    if (startDateField && startDate) {
      startDateField.value = startDate
    }
    if (endDateField && endDate) {
      endDateField.value = endDate
    }
  }
}

