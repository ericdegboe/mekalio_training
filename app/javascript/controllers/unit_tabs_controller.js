import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["tab", "list", "neighbor"]

  connect() {
    this.listTarget.setAttribute("role", "tablist")
    this.tabTargets.forEach(tab => {
      tab.setAttribute("role", "tab")
    })
    this.restore()
  }

  panel(tab) {
    return document.getElementById(tab.getAttribute("aria-controls"))
  }

  restore() {
    const target = document.getElementById(location.hash.slice(1))
    const tab = target && this.tabTargets.find(item => this.panel(item).contains(target))
    if (tab || !location.hash) this.show(tab || this.tabTarget)
    else if (!this.listTarget.querySelector('[aria-selected="true"]')) this.show(this.tabTarget)
  }

  select(event) {
    if (event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return
    event.preventDefault()
    const tab = event.currentTarget
    if (tab.hash !== location.hash) history.pushState(history.state, "", tab.hash)
    this.show(tab)
  }

  show(active) {
    const panel = this.panel(active)
    this.element.dataset.unitPanel = panel.id
    this.tabTargets.forEach(tab => {
      const selected = tab === active
      const section = this.panel(tab)
      // The PDF remains available alongside each unit section.
      const alongside = section.id === "sources-pdf" && panel.id !== "sources-pdf"
      tab.setAttribute("aria-selected", String(selected))
      tab.tabIndex = selected ? 0 : -1
      section.hidden = !selected && !alongside
      section.setAttribute("role", alongside ? "complementary" : "tabpanel")
      section.setAttribute("aria-labelledby", alongside ? "source-heading" : tab.id)
      section.tabIndex = alongside ? -1 : 0
    })
    this.neighborTargets.forEach(link => { link.hash = active.hash })
    if (panel.getBoundingClientRect().top < this.listTarget.getBoundingClientRect().bottom) {
      panel.scrollIntoView({ block: "start" })
    }
  }

  navigate(event) {
    const tabs = this.tabTargets
    const index = tabs.indexOf(event.target)
    const next = {
      ArrowRight: tabs[(index + 1) % tabs.length],
      ArrowLeft: tabs[(index + tabs.length - 1) % tabs.length],
      Home: tabs[0], End: tabs.at(-1), " ": event.target
    }[event.key]
    if (!next) return
    event.preventDefault()
    next.focus({ preventScroll: true })
    next.click()
  }
}
