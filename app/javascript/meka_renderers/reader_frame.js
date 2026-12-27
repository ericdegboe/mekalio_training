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
  })
})()
