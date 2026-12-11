import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["alignment", "comment"]

  connect() {
    this.update()
  }

  update() {
    this.commentTarget.required = this.alignmentTargets.some(
      option => option.checked && option.value === "needs_revision"
    )
  }
}
