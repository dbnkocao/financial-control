import { Controller } from "@hotwired/stimulus"

// Shows or hides target groups based on a <select>'s current value: each
// group names the value that shows it via data-visibility-show-value, and
// stays hidden otherwise. A group with no data-visibility-show-value is
// left alone, so a form can mix always-visible fields with toggled ones.
// Hidden groups have their fields disabled so a required field the user
// cannot see never blocks the submit or sends a stale value.
export default class extends Controller {
  static targets = ["select", "group"]

  connect() {
    this.update()
  }

  update() {
    const value = this.selectTarget.value

    this.groupTargets.forEach((group) => {
      const showValue = group.dataset.visibilityShowValue
      if (showValue !== undefined) {
        group.hidden = showValue !== value
        group.querySelectorAll("input, select, textarea").forEach((field) => {
          field.disabled = group.hidden
        })
      }
    })
  }
}
