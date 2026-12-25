import { Controller } from "@hotwired/stimulus"

// Turbo leaves the title alone when a frame changes the address, so the frame brings its own.
export default class extends Controller {
  static values = { text: String }

  connect() {
    document.title = this.textValue
  }
}
