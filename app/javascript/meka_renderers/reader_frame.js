// This adapter runs inside the sandboxed manuscript. Its original controls,
// grading configuration and drawing code remain in the verified reader.
(() => {
  const theme = new URLSearchParams(location.search).get("theme") === "dark" ? "dark" : "light"
  const media = window.matchMedia.bind(window)
  window.matchMedia = query => {
    const preference = query.match(/^\(prefers-color-scheme:\s*(dark|light)\)$/)
    return media(preference ? (preference[1] === theme ? "all" : "not all") : query)
  }

  window.addEventListener("DOMContentLoaded", () => {
    const content = document.getElementById("app") || document.getElementById("root")
    if (!content) return

    const report = () => {
      const height = Math.ceil(content.getBoundingClientRect().height)
      if (height > 0) parent.postMessage({ type: "meka-reader-size", height }, "*")
    }
    window.addEventListener("message", event => {
      if (event.source === parent && event.data?.type === "meka-reader-measure") report()
    })
    new ResizeObserver(report).observe(content)
    report()

    if (typeof satin !== "undefined") {
      const active = () => decodeURIComponent(location.hash.slice(1)) === satin.route
      const request = crypto.randomUUID()
      const ids = [...new Set(Object.values(satin.drawings).flatMap(drawing =>
        [drawing.preview, ...drawing.placements.map(placement => placement.asset)].filter(Boolean)))]
      const receive = event => {
        if (event.source !== parent || event.data?.type !== "meka-reader-artwork-result" || event.data.request !== request) return

        window.removeEventListener("message", receive)
        const images = event.data.images
        const drawings = Object.fromEntries(Object.entries(satin.drawings).map(([id, drawing]) => [
          id,
          { preview: images[drawing.preview],
            placements: drawing.placements.filter(placement => images[placement.asset])
              .map(placement => ({ ...placement, url: images[placement.asset] })) }
        ]))
        mountSatinArtwork(content, drawings, undefined, active)
      }
      if (active()) {
        window.addEventListener("message", receive)
        parent.postMessage({ type: "meka-reader-artwork", request, ids }, "*")
      }
    }
  })
})()
