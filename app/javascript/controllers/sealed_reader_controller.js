import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["frame"]

  connect() {
    this.url = new URL(this.frameTarget.dataset.readerUrl, document.baseURI)
    this.theme = new MutationObserver(() => this.load())
    this.theme.observe(document.documentElement, { attributes: true, attributeFilter: ["data-theme"] })
    this.load()
  }

  disconnect() {
    this.theme?.disconnect()
  }

  load() {
    this.url.searchParams.set("theme", document.documentElement.dataset.theme || "light")
    if (this.frameTarget.src !== this.url.href) this.frameTarget.src = this.url.href
  }

  measure() {
    this.frameTarget.contentWindow?.postMessage({ type: "meka-reader-measure" }, "*")
  }

  resize(event) {
    if (event.source !== this.frameTarget.contentWindow || event.data?.type !== "meka-reader-size") return
    const { height } = event.data
    if (Number.isInteger(height) && height > 0 && height <= 10000) this.frameTarget.style.height = `${height + 2}px`
  }

  navigate(event) {
    this.url.hash = event.target.value
    this.load()
  }
}
