import { Controller } from "@hotwired/stimulus"
import { mountMaterial } from "meka_renderers/material"

export default class extends Controller {
  async connect() {
    const controller = this.connection = new AbortController()
    const { signal } = controller
    try {
      await mountMaterial(this.element, signal)
      if (!signal.aborted) this.element.dataset.rendered = "true"
    } catch (error) {
      if (signal.aborted) return
      this.element.dataset.rendered = "false"
      const status = this.element.ownerDocument.createElement("span")
      status.className = "material-fallback"
      status.setAttribute("role", "status")
      status.textContent = "Illustration indisponible. Recharge la fiche."
      this.element.after(status)
      signal.addEventListener("abort", () => status.remove(), { once: true })
      console.error("MEKA · rendu du support", error)
    }
  }

  disconnect() {
    this.connection.abort()
    delete this.element.dataset.rendered
  }
}
