import { Controller } from "@hotwired/stimulus"

// Generic open/close panel: a hamburger opens it, a backdrop click, a close
// button or Escape closes it. Classes live in the HTML (data-*-class), never
// hardcoded here, so any panel can reuse this without touching the JS.
export default class extends Controller {
  static targets = ["panel", "backdrop"]
  static classes = ["open", "closed"]
  static values = { open: { type: Boolean, default: false } }

  connect() {
    this.onKeydown = this.onKeydown.bind(this)
    document.addEventListener("keydown", this.onKeydown)
  }

  disconnect() {
    document.removeEventListener("keydown", this.onKeydown)
  }

  open() {
    this.openValue = true
  }

  close() {
    this.openValue = false
  }

  toggle() {
    this.openValue = !this.openValue
  }

  onKeydown(event) {
    if (event.key === "Escape") this.close()
  }

  openValueChanged(open) {
    this.panelTarget.classList.toggle(this.openClass, open)
    this.panelTarget.classList.toggle(this.closedClass, !open)
    this.backdropTarget.classList.toggle("hidden", !open)
  }
}
