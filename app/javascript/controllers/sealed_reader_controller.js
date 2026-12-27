import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["frame"]

  connect() {
    this.images = new Map()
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

  async artwork(event) {
    const frame = this.frameTarget
    const source = event.source
    const request = event.data
    if (source !== frame.contentWindow || request?.type !== "meka-reader-artwork" || !this.url.searchParams.has("exercise")) return
    if (typeof request.request !== "string" || !Array.isArray(request.ids) || request.ids.length > 128 ||
      !request.ids.every(id => typeof id === "string" && /^[a-z0-9-]{1,90}$/.test(id))) return

    const previous = frame.src
    const pairs = await Promise.all([...new Set(request.ids)].map(async id => [id, await this.artworkData(id)]))
    if (frame.isConnected && frame.src === previous && source === frame.contentWindow) {
      source.postMessage({ type: "meka-reader-artwork-result", request: request.request,
        images: Object.fromEntries(pairs.filter(([, url]) => url)) }, "*")
    }
  }

  artworkData(id) {
    if (!this.images.has(id)) {
      const url = `/admin/bibliotheque-svg/3d-satinee/${id}/image`
      const load = fetch(url, { credentials: "same-origin", redirect: "error" }).then(async response => {
        if (!response.ok || response.headers.get("Content-Type")?.split(";")[0] !== "image/png") return null

        const blob = await response.blob()
        return new Promise((resolve, reject) => {
          const reader = new FileReader()
          reader.onload = () => resolve(reader.result)
          reader.onerror = reject
          reader.readAsDataURL(blob)
        })
      }).catch(() => null)
      this.images.set(id, load)
    }
    return this.images.get(id)
  }

  navigate(event) {
    this.url.hash = event.target.value
    this.load()
  }
}
