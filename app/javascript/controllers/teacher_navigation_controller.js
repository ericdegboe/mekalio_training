import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["toggle", "drawer"]

  connect() {
    this.mobile = window.matchMedia("(max-width: 900px)")
    this.reset = this.reset.bind(this)
    this.mobile.addEventListener("change", this.reset)
    document.addEventListener("turbo:before-cache", this.reset)
  }

  disconnect() {
    this.mobile.removeEventListener("change", this.reset)
    document.removeEventListener("turbo:before-cache", this.reset)
  }

  open() {
    this.drawerTarget.showModal()
    this.toggleTarget.setAttribute("aria-expanded", "true")
  }

  close() {
    if (this.drawerTarget.open) this.drawerTarget.close()
  }

  closeOnBackdrop(event) {
    if (event.target === this.drawerTarget) this.close()
  }

  didClose() {
    this.toggleTarget.setAttribute("aria-expanded", "false")
  }

  reset() {
    this.close()
    this.didClose()
  }
}
