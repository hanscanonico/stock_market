import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  change() {
    this.element.requestSubmit()
  }

  // A choice that was not taken goes back to what the page shows. One that the next click overtook has no success at all.
  settle({ detail: { success } }) {
    if (success === false) this.element.reset()
  }
}
