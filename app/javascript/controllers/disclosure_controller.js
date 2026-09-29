import { Controller } from "@hotwired/stimulus"

// Generic open/close panel: a trigger opens/toggles it, an optional backdrop
// click or Escape closes it. Classes live in the HTML (data-*-class), never
// hardcoded here, so any panel (an off-canvas sidebar, an inline dropdown)
// can reuse this without touching the JS. backdrop and trigger are optional.
export default class extends Controller {
  static targets = ["panel", "backdrop", "trigger"]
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
    if (this.hasBackdropTarget) this.backdropTarget.classList.toggle("hidden", !open)
    if (this.hasTriggerTarget) this.triggerTarget.setAttribute("aria-expanded", open)
  }
}
