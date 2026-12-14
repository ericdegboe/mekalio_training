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
document.querySelectorAll(".block > div:not(.subjects), .subjects article, #participer section, .footer-logo").forEach(element => {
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
