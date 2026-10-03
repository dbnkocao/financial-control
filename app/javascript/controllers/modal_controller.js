import { Controller } from "@hotwired/stimulus"

// Drives one shared <dialog>: a row button opens it prefilled from its own
// data-url, data-description and data-category-id; the form closes it again
// once Turbo reports a successful submit, and stays open to show errors.
export default class extends Controller {
  static targets = ["dialog", "form", "description", "category", "pattern", "rule", "similar", "errors"]

  open(event) {
    const { url, description, categoryId } = event.currentTarget.dataset

    this.formTarget.action = url
    this.descriptionTarget.textContent = description
    this.patternTarget.value = description
    this.categoryTarget.value = categoryId
    this.ruleTarget.checked = false
    this.similarTarget.checked = false
    this.errorsTarget.replaceChildren()
    this.dialogTarget.showModal()
  }

  close() {
    this.dialogTarget.close()
  }

  submitEnd(event) {
    if (event.detail.success) this.close()
  }
}
