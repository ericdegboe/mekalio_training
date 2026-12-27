import { Controller } from "@hotwired/stimulus"

const normalize = text => text.toLocaleLowerCase("fr").normalize("NFD").replace(/\p{M}/gu, "").replaceAll("œ", "oe")

// Use a separate SVG document for each thumbnail and its enlarged version.
// Pattern identifiers and colours then remain local to the drawing.
function imageSource(svg, outline) {
  const template = document.createElement("template")
  template.innerHTML = svg.trim()
  const node = template.content.firstElementChild
  if (node?.localName !== "svg") throw new Error("Dessin SVG manquant")
  node.removeAttribute("height")
  node.removeAttribute("width")
  node.setAttribute("color", "#193c46")
  if (outline) {
    node.setAttribute("fill", "none")
    node.setAttribute("stroke", "currentColor")
    node.setAttribute("stroke-width", "1.8")
    node.setAttribute("stroke-linecap", "round")
    node.setAttribute("stroke-linejoin", "round")
  }
  return "data:image/svg+xml;charset=utf-8," + encodeURIComponent(new XMLSerializer().serializeToString(node))
}

export default class extends Controller {
  static values = { section: String }
  static targets = ["data", "tiles", "card", "query", "subject", "library", "count", "dialog", "name", "origin", "position", "preview"]

  async connect() {
    if (!this.hasDataTarget) return
    try {
      const { artwork } = await import("meka_renderers/gallery")
      const items = await artwork(this.sectionValue, JSON.parse(this.dataTarget.textContent))
      if (!this.element.isConnected) return
      this.entries = items.map(({ svg, ...item }) => ({
        ...item, search: normalize(Object.values(item).join(" ")),
        url: item.url || imageSource(svg, this.sectionValue === "icones" || item.library === "Critères")
      }))
      this.options(this.subjectTarget, this.entries.map(e => e.subject), "Toutes les matières")
      this.chooseSubject()
    } catch (error) {
      this.countTarget.textContent = "Impossible de charger les dessins. Recharge la page."
      console.error("MEKA · Bibliothèque SVG", error)
    }
  }

  disconnect() {
    if (this.hasDialogTarget) this.dialogTarget.close()
  }

  changeUnit(event) {
    event.target.form.requestSubmit()
  }

  options(select, values, label) {
    const unique = [...new Set(values)]
    select.replaceChildren(new Option(label, ""), ...unique.map(value => new Option(value, value)))
    select.hidden = unique.length < 2
  }

  chooseSubject() {
    const subject = this.subjectTarget.value
    this.selected = this.entries.filter(e => !subject || e.subject === subject)
    this.options(this.libraryTarget, this.selected.map(e => e.library), "Toutes les bibliothèques")
    this.filter()
  }

  reset() {
    this.queryTarget.value = this.subjectTarget.value = ""
    this.chooseSubject()
    this.queryTarget.focus()
  }

  filter() {
    if (!this.selected) return
    const words = normalize(this.queryTarget.value).trim().split(/\s+/)
    const library = this.libraryTarget.value
    this.results = this.selected.filter(e => (!library || e.library === library) && words.every(word => e.search.includes(word)))
    const count = this.results.length
    this.countTarget.textContent = count ? count + (count === 1 ? " visuel" : " visuels") : "Aucun résultat. Essaie un autre mot ou réinitialise les filtres."
    const fragment = document.createDocumentFragment()
    this.results.forEach((item, i) => {
      const card = this.cardTarget.content.firstElementChild.cloneNode(true)
      card.dataset.index = i
      const img = new Image()
      img.alt = ""
      img.loading = "lazy"
      img.src = item.url
      card.querySelector(".svg-paper").append(img)
      card.querySelector("strong").textContent = item.name
      const subject = item.subject === "Mathématiques" ? "Maths" : item.subject
      card.querySelector(".svg-caption").textContent = subject + " · " + item.library
      fragment.append(card)
    })
    this.tilesTarget.replaceChildren(fragment)
  }

  open(event) {
    this.show(Number(event.currentTarget.dataset.index))
    this.dialogTarget.showModal()
  }

  show(index) {
    const length = this.results.length
    this.index = (index + length) % length
    const item = this.results[this.index]
    this.nameTarget.textContent = item.name
    this.originTarget.textContent = item.subject + " · " + item.library + " · " + item.key
    this.positionTarget.textContent = (this.index + 1) + " / " + length
    const img = new Image()
    img.alt = item.name
    img.src = item.url
    this.previewTarget.replaceChildren(img)
    for (const button of this.dialogTarget.querySelectorAll("footer button")) button.disabled = length === 1
  }

  previous() { this.show(this.index - 1) }
  next() { this.show(this.index + 1) }
}
