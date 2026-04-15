// frozen_string_literal: true

import { Controller } from "@hotwired/stimulus"
import TomSelect from "tom-select"

export default class extends Controller {
  connect() {
    this.tomSelect = new TomSelect(this.element, {
      create: false,
      allowEmptyOption: true,
      maxOptions: null
    })
  }

  disconnect() {
    this.tomSelect?.destroy()
  }
}
