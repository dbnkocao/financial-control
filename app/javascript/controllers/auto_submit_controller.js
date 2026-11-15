import { Controller } from "@hotwired/stimulus"

// Submits its form as soon as a field changes; text fields wait for a short
// pause in typing so each keystroke does not fire a request.
const TYPING_PAUSE_MS = 300

export default class extends Controller {
  disconnect() {
    clearTimeout(this.timeout)
  }

  submit() {
    clearTimeout(this.timeout)
    this.element.requestSubmit()
  }

  debouncedSubmit() {
    clearTimeout(this.timeout)
    this.timeout = setTimeout(() => this.element.requestSubmit(), TYPING_PAUSE_MS)
  }
}
