import { Controller } from "@hotwired/stimulus"

// Lets the user reveal what they typed in a password field. The toggle
// button swaps the input between type="password" and type="text", flips
// the eye / eye-slash icons and keeps its accessible name and
// aria-pressed in step so screen readers announce the current state.
export default class extends Controller {
  static targets = ["input", "button", "showIcon", "hideIcon"]

  toggle() {
    const reveal = this.inputTarget.type === "password"

    this.inputTarget.type = reveal ? "text" : "password"
    this.showIconTarget.classList.toggle("hidden", reveal)
    this.hideIconTarget.classList.toggle("hidden", !reveal)
    this.buttonTarget.setAttribute("aria-pressed", reveal)
    this.buttonTarget.setAttribute("aria-label", reveal ? "Ocultar senha" : "Mostrar senha")
  }
}
