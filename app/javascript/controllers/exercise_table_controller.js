import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  toggle(event) {
    if (event.target.closest("a")) return

    const summary = event.currentTarget
    const button = summary.querySelector(".exercise-row-toggle")
    const detail = summary.nextElementSibling
    const expanded = detail.hidden

    detail.hidden = !expanded
    button.setAttribute("aria-expanded", String(expanded))
  }
}
