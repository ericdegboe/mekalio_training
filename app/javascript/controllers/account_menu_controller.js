import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  close() {
    this.element.open = false
  }

  outside(event) {
    if (this.element.open && !this.element.contains(event.target)) this.close()
  }

  escape(event) {
    if (!this.element.open) return
    event.preventDefault()
    event.stopPropagation()
    this.close()
    this.element.querySelector("summary").focus()
  }
}
