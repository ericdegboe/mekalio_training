const menu = document.querySelector(".menu")
function toggleMenu(open) {
  menu.setAttribute("aria-expanded", String(open))
  document.querySelector("#links").classList.toggle("visible", open)
}
menu.addEventListener("click", () => toggleMenu(menu.getAttribute("aria-expanded") !== "true"))
document.querySelector("#links").addEventListener("click", () => toggleMenu(false))
document.addEventListener("keydown", event => {
  if (event.key === "Escape" && menu.getAttribute("aria-expanded") === "true") {
    toggleMenu(false)
    menu.focus()
  }
})

const sections = new IntersectionObserver(entries => {
  for (const entry of entries) {
    if (!entry.isIntersecting) continue
    entry.target.classList.add("arrive")
    sections.unobserve(entry.target)
  }
}, { rootMargin: "0px 0px -4%" })
document.querySelectorAll(".block > div:not(.subjects), .subjects article, #participer section").forEach(element => {
  sections.observe(element)
})

// Keep the native multiple select as the form control and no-script fallback.
function enhanceSelect(select) {
  const field = select.closest(".signup-form > div")
  const label = field.querySelector("label")
  const button = document.createElement("button")
  const list = document.createElement("div")
  const value = document.createElement("span")
  const error = document.createElement("span")
  field.classList.add("multi")
  button.type = "button"
  button.id = select.id + "-button"
  label.htmlFor = button.id
  label.id = select.id + "-label"
  value.id = select.id + "-value"
  error.id = select.id + "-error"
  error.setAttribute("role", "alert")
  list.id = select.id + "-options"
  list.setAttribute("role", "listbox")
  list.setAttribute("aria-multiselectable", "true")
  list.setAttribute("aria-labelledby", label.id)
  button.setAttribute("aria-haspopup", "listbox")
  button.setAttribute("aria-controls", list.id)
  button.setAttribute("aria-labelledby", label.id + " " + value.id)
  button.setAttribute("aria-describedby", error.id)
  button.append(value)
  field.append(button, list, error)
  select.hidden = true
  select.required = false

  function close() {
    list.hidden = true
    button.setAttribute("aria-expanded", "false")
  }

  function showValue() {
    const selected = Array.from(select.selectedOptions, option => option.text)
    button.classList.toggle("empty", !selected.length)
    value.textContent = selected.length ? selected.join(", ") : select.dataset.placeholder
    button.title = selected.join(", ")
    if (selected.length > 2) value.textContent = selected.slice(0, 2).join(", ") + " +" + (selected.length - 2)
    if (button.disabled) value.textContent = "Choisissez d’abord le pays"
    error.textContent = ""
    button.removeAttribute("aria-invalid")
  }

  function refresh() {
    close()
    button.disabled = !select.options.length
    list.replaceChildren()
    for (const option of select.options) {
      const row = document.createElement("button")
      row.type = "button"
      row.tabIndex = -1
      row.textContent = option.text
      row.setAttribute("role", "option")
      row.setAttribute("aria-selected", String(option.selected))
      row.addEventListener("click", () => {
        option.selected = !option.selected
        row.setAttribute("aria-selected", String(option.selected))
        showValue()
        row.focus({ preventScroll: true })
      })
      list.append(row)
    }
    showValue()
  }

  function open() {
    list.hidden = false
    button.setAttribute("aria-expanded", "true")
    const rect = button.getBoundingClientRect()
    const below = window.innerHeight - rect.bottom
    list.classList.toggle("above", below < list.offsetHeight + 12 && rect.top > below)
    const active = list.querySelector('[aria-selected="true"]') || list.firstElementChild
    active.focus({ preventScroll: true })
    active.scrollIntoView({ block: "nearest" })
  }

  button.addEventListener("click", () => list.hidden ? open() : close())
  field.addEventListener("focusout", event => {
    if (event.relatedTarget && !field.contains(event.relatedTarget)) close()
  })
  document.addEventListener("pointerdown", event => {
    if (!field.contains(event.target)) close()
  })
  field.addEventListener("keydown", event => {
    if (event.key === "Escape" && !list.hidden) {
      event.preventDefault()
      close()
      button.focus()
    }
    if (!["ArrowDown", "ArrowUp", "Home", "End"].includes(event.key)) return
    event.preventDefault()
    if (list.hidden) return open()
    const target = {
      ArrowDown: event.target.nextElementSibling, ArrowUp: event.target.previousElementSibling,
      Home: list.firstElementChild, End: list.lastElementChild
    }[event.key]
    if (target && list.contains(target)) target.focus()
  })
  select.form.addEventListener("submit", event => {
    if (select.selectedOptions.length) return
    if (!event.defaultPrevented) button.focus()
    event.preventDefault()
    error.textContent = "Sélectionnez au moins une option."
    button.setAttribute("aria-invalid", "true")
  })
  refresh()
  return refresh
}

const country = document.querySelector(".signup-form select[autocomplete=country]")
if (country) {
  const signupForm = country.form
  const phone = signupForm.querySelector("input[type=tel]")
  const grades = signupForm.querySelector("[data-systems]")
  const subjects = signupForm.querySelector("[data-common]")
  const systems = grades && JSON.parse(grades.dataset.systems)
  const common = subjects && JSON.parse(subjects.dataset.common)
  const local = subjects && JSON.parse(subjects.dataset.local)
  const refresh = new Map(Array.from(signupForm.querySelectorAll("select[multiple]"), select => [select, enhanceSelect(select)]))
  let previousDial = ""

  function updateChoices(select, choices) {
    const previous = new Set(Array.from(select.selectedOptions, option => option.value))
    select.replaceChildren(...choices.map(name => new Option(name, name, false, previous.has(name))))
    refresh.get(select)()
  }

  function updateProfile() {
    const { dial = "", system } = country.selectedOptions[0].dataset
    if (!phone.value || phone.value === previousDial) phone.value = dial
    previousDial = dial
    if (grades) updateChoices(grades, systems[system] || [])
    if (subjects) updateChoices(subjects, common.concat(local[country.value] || []))
  }

  country.addEventListener("change", updateProfile)
  window.addEventListener("pageshow", updateProfile)
  updateProfile()
}

// Fold the M around its spine. The original SVG stays in place between turns.
function animateBook(symbol) {
  const reduced = matchMedia("(prefers-reduced-motion: reduce)")
  const book = document.createElementNS("http://www.w3.org/2000/svg", "g")
  book.setAttribute("transform", symbol.getAttribute("transform"))
  const duration = 2900
  const sides = [1, -1].map(direction => {
    const side = book.appendChild(document.createElementNS(book.namespaceURI, "g"))
    if (direction < 0) side.setAttribute("transform", "translate(100 0) scale(-1 1)")
    const path = () => side.appendChild(document.createElementNS(book.namespaceURI, "path"))
    const layers = { binding: path(), cover: path(), leaf: path() }
    layers.leaf.setAttribute("stroke", "black")
    return layers
  })
  const ease = t => t * t * (3 - 2 * t)
  const ramp = (t, from, to) => ease(Math.max(0, Math.min(1, (t - from) / (to - from))))

  // Left-hand outlines, mirrored for the right half. Keep the same points
  // from one pose to the next so the lower strokes curl into the spine.
  function outline(letter, open, closed) {
    const coords = path => path.match(/-?[0-9.]+/g).map(Number)
    const [a, b, c] = [letter, open, closed].map(coords)
    return (paper, fold) => {
      let i = 0
      return letter.replace(/-?[0-9.]+/g, () => {
        const value = a[i] + (b[i] - a[i]) * paper
        return value + (c[i++] - value) * fold
      })
    }
  }
  const coverShape = outline(
    "M0 0 Q26 0 47 22 L47 47 Q32 32 17 29 L17 75 L0 85Z",
    "M0 9 Q24 6 48 21 L48 72 Q26 57 0 60 L0 60 L0 60Z",
    "M36 -3 Q39 -3 42 -3 L42 70 Q40 70 36 70 L36 70 L36 70Z"
  )
  const bindingShape = outline(
    "M22 36 Q35 39 47 54 L47 65 Q36 52 22 48Z",
    "M0 65 Q26 62 48 77 L48 85 Q26 70 0 73Z",
    "M42 69 Q42 78 50.1 78 L50.1 84 Q36 84 36 69Z"
  )
  function draw(time) {
    const paper = ramp(time, 0, 510) - ramp(time, 2350, duration)
    const fold = ramp(time, 410, 1280) - ramp(time, 1510, 2440)
    const back = bindingShape(paper, fold)
    const front = coverShape(paper, fold)
    sides.forEach(({ binding, cover, leaf }, i) => {
      binding.setAttribute("d", back)
      cover.setAttribute("d", front)
      // The loose leaves lift before the covers and settle after them.
      const turn = ramp(time, 400 - i * 110, 1200 - i * 100) - ramp(time, 1620 + i * 110, 2440 + i * 80)
      const lift = Math.sin(turn * Math.PI / 2)
      const x = 1 + 44 * turn
      const top = 9 - 18 * lift + 11 * turn ** 4
      const bottom = 60 - 6 * lift + 16 * turn ** 4
      const curve = 22 * (1 - turn)
      const hinge = 48.5
      const edge = 2 + 19 * (1 - fold)
      leaf.setAttribute("d", `M${x} ${top} Q${x+curve} ${top-curve/8} ${hinge} ${edge}
        V72 Q${x+curve} ${bottom-curve/8} ${x} ${bottom}Z`)
      leaf.setAttribute("stroke-width", 3 * ramp(turn - fold, 0, .13))
      leaf.setAttribute("opacity", ramp(time, 430, 620) - ramp(time, 2310, 2480))
    })
  }

  let frame, timer, start, visible
  function schedule(delay) {
    timer = setTimeout(() => { frame = requestAnimationFrame(tick) }, delay)
  }
  function tick(now) {
    if (start === undefined) {
      start = now
      symbol.after(book)
      symbol.style.display = "none"
    }
    const elapsed = now - start
    if (elapsed < duration) {
      draw(elapsed)
      frame = requestAnimationFrame(tick)
    } else {
      reset()
      schedule(3400)
    }
  }
  function reset() {
    clearTimeout(timer)
    cancelAnimationFrame(frame)
    start = undefined
    book.remove()
    symbol.style.display = ""
  }
  function update() {
    reset()
    if (!visible || reduced.matches || document.hidden) return
    schedule(450)
  }
  new IntersectionObserver(([entry]) => {
    visible = entry.isIntersecting
    update()
  }).observe(symbol.ownerSVGElement)
  reduced.addEventListener("change", update)
  document.addEventListener("visibilitychange", update)
}
animateBook(document.querySelector(".footer-symbol"))
