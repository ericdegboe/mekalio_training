import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  navigate(event) {
    if (event.defaultPrevented || event.repeat || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return
    if (event.key !== "ArrowLeft" && event.key !== "ArrowRight") return
    if (event.target.isContentEditable || event.target.closest("input, textarea, select, button, [role=tablist], [role=slider]") ||
        document.querySelector("dialog[open], #edition[open]") || !window.getSelection().isCollapsed) return
    const direction = event.key === "ArrowLeft" ? "prev" : "next"
    const link = this.element.querySelector('a[rel="' + direction + '"]')
    if (!link) return
    event.preventDefault()
    link.click()
  }
}
