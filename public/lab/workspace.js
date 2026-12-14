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

const scenarios = [
  ["« J’ai trouvé 12. »", "Combien de jetons peux-tu déplacer pour remplir la boîte de gauche ?", 0],
  ["L’enfant déplace un jeton, puis s’arrête.", "Regarde la boîte de gauche. Peux-tu remplir la dernière case vide ?", 1],
  ["« Je ne sais pas quoi faire. »", "Prends un jeton de droite et place-le dans une case vide à gauche.", 0],
  ["« Ça fait 13 ! »", "Oui ! Peux-tu expliquer comment la boîte de dix t’a aidé à compter ?", 2]
]
const hint = document.getElementById("hint")
const observation = document.getElementById("observation")
const move = document.getElementById("move")
const listen = document.getElementById("listen")
const buttons = document.querySelectorAll("[data-scenario]")
const synth = window.speechSynthesis
let scenario = 0
let transferred = 0
let speech

function stopVoice() {
  if (speech) synth.cancel()
  speech = null
  listen.textContent = "Écouter"
}

function display(message, prompt) {
  stopVoice()
  observation.textContent = message
  hint.textContent = prompt
  document.getElementById("frame").innerHTML = window.MekalioToolsSvg.renderTool("boite_de_10", {
    double: true,
    first_box: { tokens_a: 8, tokens_b: transferred },
    second_box: { tokens_b: 5 - transferred },
    show_transfer_arrow: transferred < 2,
    highlight_empty: scenario !== 2 && transferred < 2
  })
  document.querySelector("#frame svg").setAttribute("aria-label",
    "Deux boîtes de dix. À gauche, " + (8 + transferred) + " jetons. À droite, " + (5 - transferred) + " jetons.")
  move.disabled = transferred === 2
}

function selectScenario(index) {
  scenario = index
  const [message, prompt, count] = scenarios[index]
  transferred = count
  buttons.forEach((button, i) => button.setAttribute("aria-pressed", String(i === index)))
  display(message, prompt)
}

buttons.forEach((button, i) => button.addEventListener("click", () => selectScenario(i)))
document.getElementById("reset").addEventListener("click", () => selectScenario(scenario))
move.addEventListener("click", () => {
  transferred++
  if (transferred === 1) {
    display("Un jeton a changé de boîte.", scenarios[1][1])
  } else {
    display("La boîte de gauche est pleine.", "Tu as fait une dizaine. Combien de jetons restent à droite ? Combien en as-tu en tout ?")
  }
})
if (synth && window.SpeechSynthesisUtterance) {
  listen.hidden = false
  listen.addEventListener("click", () => {
    if (speech) return stopVoice()
    const utterance = new SpeechSynthesisUtterance(hint.textContent)
    speech = utterance
    utterance.lang = "fr-FR"
    utterance.rate = 0.92
    utterance.onend = () => { if (speech === utterance) stopVoice() }
    utterance.onerror = () => {
      if (speech === utterance) {
        stopVoice()
        listen.textContent = "Voix indisponible"
      }
    }
    listen.textContent = "Arrêter"
    synth.speak(utterance)
  })
  window.addEventListener("pagehide", stopVoice)
}
selectScenario(0)

const choices = document.querySelectorAll("[data-choice]")
const analysis = document.querySelector(".analysis")
choices.forEach(button => button.addEventListener("click", () => {
  choices.forEach(choice => { choice.disabled = true })
  button.classList.add("chosen")
  analysis.hidden = false
  analysis.querySelector("strong").textContent = "Votre choix : " + button.dataset.choice + " · Indice recommandé : B"
  analysis.querySelector(".retry").focus({ preventScroll: true })
}))
document.querySelector(".retry").addEventListener("click", () => {
  analysis.hidden = true
  choices.forEach(choice => {
    choice.disabled = false
    choice.classList.remove("chosen")
  })
  choices[0].focus()
})
