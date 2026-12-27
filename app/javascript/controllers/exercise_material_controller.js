import { Controller } from "@hotwired/stimulus"
import { renderMaterial } from "meka_renderers/material"

export default class extends Controller {
  static targets = ["input", "canvas", "tile"]

  async connect() {
    const controller = this.connection = new AbortController()
    const { signal } = controller
    try {
      const material = JSON.parse(this.inputTarget.textContent)
      const atlas = material.bank && this.element.ownerDocument.getElementById(`meka-atlas-${material.bank}`)
      await renderMaterial(material, {
        canvas: this.hasCanvasTarget ? this.canvasTarget : null,
        tiles: this.tileTargets,
        choices: this.element.closest(".collection-task")?.querySelectorAll("[data-choice]") || [],
        answers: this.element.closest(".collection-task")?.querySelectorAll("[data-response-field]") || [],
        atlas: atlas && JSON.parse(atlas.textContent),
        signal
      })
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
