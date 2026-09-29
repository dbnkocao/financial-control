import { Controller } from "@hotwired/stimulus"

// Shows or hides target groups based on a <select>'s current value: each
// group names the value that shows it via data-visibility-show-value, and
// stays hidden otherwise. A group with no data-visibility-show-value is
// left alone, so a form can mix always-visible fields with toggled ones.
export default class extends Controller {
  static targets = ["select", "group"]

  connect() {
    this.update()
  }

  update() {
    const value = this.selectTarget.value

    this.groupTargets.forEach((group) => {
      const showValue = group.dataset.visibilityShowValue
      if (showValue !== undefined) group.hidden = showValue !== value
    })
  }
}
