import { Controller } from "@hotwired/stimulus"

// Each preview stays inside the authenticated page. Never put PDF content
// into a Turbo snapshot, localStorage, a data URI or a client-side cache.
export default class extends Controller {
  static targets = ["tab", "page", "dialog", "viewport", "caption"]

  connect() {
    const first = this.element.querySelector(".pdf-frame img")
    if (first?.complete && !first.naturalWidth) this.unavailable(first)
  }

  select({ currentTarget: tab }) {
    const id = tab.getAttribute("aria-controls")
    this.tabTargets.forEach(button => button.setAttribute("aria-pressed", String(button === tab)))
    this.pageTargets.forEach(page => {
      page.hidden = page.id !== id
      if (page.hidden) return
      const link = page.querySelector(".pdf-frame")
      if (link.querySelector("img")) return
      const img = new Image()
      img.alt = link.dataset.description
      img.decoding = "async"
      img.addEventListener("error", () => this.unavailable(img), { once: true })
      link.querySelector(".pdf-paper").append(img)
      link.hidden = false
      link.nextElementSibling.hidden = true
      img.src = link.href
    })
  }

  failure(event) { this.unavailable(event.target) }

  unavailable(img) {
    const link = img.closest(".pdf-frame")
    if (!link) return
    link.hidden = true
    link.nextElementSibling.hidden = false
    img.remove()
  }

  zoom(event) {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return
    const link = event.currentTarget
    const img = link.querySelector("img")
    if (!img?.naturalWidth || !this.dialogTarget.showModal) return
    event.preventDefault()
    this.origin = link
    this.captionTarget.textContent = img.alt
    this.viewportTarget.append(img.closest(".pdf-paper"))
    this.dialogTarget.showModal()
    this.viewportTarget.scrollTo(0, 0)
  }

  resize({ currentTarget: button }) {
    const full = this.viewportTarget.classList.toggle("magnified")
    button.setAttribute("aria-pressed", String(full))
    button.textContent = full ? "Ajuster" : "Agrandir"
  }

  restore() {
    if (!this.origin) return
    this.origin.append(this.viewportTarget.querySelector(".pdf-paper"))
    if (this.viewportTarget.classList.contains("magnified")) {
      this.resize({ currentTarget: this.dialogTarget.querySelector("[aria-pressed]") })
    }
    this.origin.focus({ preventScroll: true })
    this.origin = null
  }

  disconnect() {
    if (this.hasDialogTarget && this.dialogTarget.open) this.dialogTarget.close()
  }
}
