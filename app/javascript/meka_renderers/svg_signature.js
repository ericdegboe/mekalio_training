// The inventory and the live preview must identify the same source drawing.
export function svgSignature(svg) {
  const ignored = /^(aria-|data-)|^(role|tabindex|focusable|xmlns(:xlink)?|id)$/
  const descriptions = new Set(["title", "desc", "metadata"])
  const ids = new Map([...svg.querySelectorAll("[id]")].map((node, i) => [node.id, `svg-id-${i}`]))
  const ref = value => value.replace(/#([\w:.-]+)/g, (match, id) => ids.has(id) ? "#" + ids.get(id) : match)

  function canonical(node) {
    if (node.nodeType === Node.TEXT_NODE) {
      return node.parentElement?.closest("text, tspan, textPath, style") ? node.nodeValue : null
    }
    if (node.nodeType !== Node.ELEMENT_NODE || descriptions.has(node.localName)) return null
    const attrs = [...node.attributes].filter(attr => !ignored.test(attr.name))
      .filter(attr => node !== svg || !svg.hasAttribute("viewBox") || !["width", "height"].includes(attr.name))
      .map(attr => {
        if (attr.name === "class" && /\bpupil-(?:collection|native)-answer-art\b/.test(attr.value)) {
          return [attr.name, attr.value.replace(/(?:^|\s)pupil-(?:collection|native)-answer-art\b/g, "").trim()]
        }
        return [attr.name, ref(attr.value)]
      }).filter(([name, value]) => name !== "class" || value || node.getAttribute("class") === "")
      .sort(([a], [b]) => a.localeCompare(b))
    return [node.localName, attrs, [...node.childNodes].map(canonical).filter(item => item !== null)]
  }

  return JSON.stringify(canonical(svg))
}

