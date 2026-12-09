import { Controller } from "@hotwired/stimulus"

// Mobile keeps a compact A/B comparison next to the scores. The full evidence
// remains available on demand, and side by side with the form on desktop.
export default class extends Controller {
  static values = { readonly: Boolean }

  connect() {
    this.mobile = window.matchMedia("(max-width: 900px)")
    this.applyLayout = () => { this.element.open = this.readonlyValue || !this.mobile.matches }
    this.applyLayout()
    this.mobile.addEventListener("change", this.applyLayout)
  }

  disconnect() {
    this.mobile.removeEventListener("change", this.applyLayout)
  }
}
