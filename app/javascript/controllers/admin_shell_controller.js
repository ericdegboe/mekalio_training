import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["theme", "toggle", "sidebar", "content"]

  connect() {
    this.apply(document.documentElement.dataset.theme)
    this.wide = window.matchMedia("(min-width: 901px)")
    this.restore = () => this.close()
    this.wide.addEventListener("change", this.restore)
  }

  disconnect() {
    this.wide.removeEventListener("change", this.restore)
  }

  apply(theme) {
    document.documentElement.dataset.theme = theme === "dark" ? "dark" : "light"
    this.themeTargets.forEach(button => button.setAttribute("aria-pressed", button.dataset.value === document.documentElement.dataset.theme))
  }

  choose({ currentTarget }) {
    this.apply(currentTarget.dataset.value)
    try { localStorage.setItem("meka.admin.theme", currentTarget.dataset.value) } catch { /* Storage can be disabled. */ }
  }

  open() {
    this.element.classList.add("nav-open")
    this.toggleTarget.setAttribute("aria-expanded", "true")
    this.contentTarget.inert = true
    this.sidebarTarget.querySelector("button").focus()
  }

  close() {
    if (!this.element.classList.contains("nav-open")) return
    this.element.classList.remove("nav-open")
    this.toggleTarget.setAttribute("aria-expanded", "false")
    this.contentTarget.inert = false
    this.toggleTarget.focus({ preventScroll: true })
  }
}
