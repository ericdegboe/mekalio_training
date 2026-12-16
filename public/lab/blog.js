(() => {
  document.querySelectorAll(".essay-ten").forEach(figure => {
    const button = figure.querySelector("button")
    button.hidden = false
    button.addEventListener("click", () => {
      const split = figure.classList.toggle("split-ten")
      button.setAttribute("aria-pressed", String(split))
      button.textContent = split ? "Revenir au départ" : "Compléter la dizaine"
      figure.querySelector("figcaption").textContent = split ? "(8 + 2) + 3 = 10 + 3" : "8 + 5"
    })
  })

  const sections = Array.from(document.querySelectorAll(".essay-sections a"))
  if (sections.length) {
    function markSection() {
      const active = sections.filter(link => document.querySelector(link.hash).getBoundingClientRect().top < innerHeight * .35).pop()
      sections.forEach(link => {
        if (link === active) link.setAttribute("aria-current", "location")
        else link.removeAttribute("aria-current")
      })
    }
    markSection()
    document.addEventListener("scroll", markSection, { passive: true })
  }
})()
