import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["type", "panel", "filters", "search", "subject"]

  connect() {
    this.update()
  }

  update() {
    const kind = this.typeTarget.value
    this.panelTargets.forEach(panel => {
      panel.hidden = panel.dataset.kind !== kind
      panel.disabled = panel.hidden
    })
    this.filtersTarget.hidden = kind === "blind_duel"
    this.filter()
  }

  get panel() {
    return this.panelTargets.find(panel => !panel.hidden)
  }

  filter() {
    if (!this.panel || this.panel.dataset.kind === "blind_duel") return
    const terms = this.normalize(this.searchTarget.value).split(/\s+/).filter(Boolean)
    const subject = this.subjectTarget.value
    const rows = Array.from(this.panel.querySelectorAll("[data-choice]"))
    rows.forEach(row => {
      const text = this.normalize(row.querySelector("label").textContent)
      row.hidden = (subject && row.dataset.subject !== subject) || !terms.every(term => text.includes(term))
    })
    this.panel.querySelector("[data-empty]").hidden = rows.some(row => !row.hidden)
    this.count()
  }

  count() {
    if (!this.panel || this.panel.dataset.kind === "blind_duel") return
    const size = this.panel.querySelectorAll("input:checked").length
    const label = this.panel.dataset.kind === "review_unit" ? "unité" : "notion"
    const plural = size > 1 ? "s" : ""
    this.panel.querySelector("[data-selection-count]").textContent = size + " " + label + plural + " sélectionnée" + plural
    this.panel.querySelector('[data-action="mission-target#selectVisible"]').disabled =
      !this.panel.querySelector("[data-choice]:not([hidden]) input:not(:checked)")
    this.panel.querySelector('[data-action="mission-target#clear"]').disabled = size === 0
  }

  selectVisible() {
    this.panel.querySelectorAll("[data-choice]:not([hidden]) input").forEach(box => { box.checked = true })
    this.count()
  }

  clear() {
    this.panel.querySelectorAll("input:checked").forEach(box => { box.checked = false })
    this.count()
  }

  version(event) {
    const select = event.currentTarget
    const row = select.closest("[data-choice]")
    row.querySelector("input").value = select.value
    row.querySelector("strong").textContent = select.dataset.code + " · " + select.selectedOptions[0].dataset.title
    this.filter()
  }

  normalize(value) {
    return value.normalize("NFD").replace(/\p{M}/gu, "").toLocaleLowerCase("fr").trim()
  }
}
