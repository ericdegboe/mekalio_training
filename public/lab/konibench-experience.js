import { criteria, evaluate, turn } from "./konibench-session.js?v=3"

const $ = selector => document.querySelector(selector)
const history = []
const finish = $("#kb-finish")
const following = $("#kb-following")
const predictions = document.querySelectorAll(".kb-decision button")
const options = $("#kb-options")
const answer = $("#kb-title span")
const firstAnswer = answer.textContent

function element(tag, text) {
  const item = document.createElement(tag)
  item.textContent = text
  return item
}

function focusHeading(heading) {
  heading.focus({ preventScroll: true })
  window.scrollTo({ top: 0, behavior: "instant" })
}

function play() {
  const scene = turn(history)
  $("#kb-count").textContent = "Étape " + (history.length + 1) + " sur 4"
  $(".kb-track span").style.width = (history.length + 1) * 25 + "%"
  answer.textContent = scene.question ?? firstAnswer

  $("#notebook-title").textContent = "Dans le cahier d’Awa, 8 + 5 = " + scene.answer
  for (const path of document.querySelectorAll("[data-digit]")) {
    path.toggleAttribute("hidden", Number(path.dataset.digit) !== scene.answer % 10)
  }
  $("#kb-wrong").toggleAttribute("hidden", scene.answer === 13)
  $("#kb-correct").toggleAttribute("hidden", scene.answer !== 13)
  options.replaceChildren()
  scene.options.forEach((choice, i) => {
    const button = document.createElement("button")
    const letter = "ABC"[i]
    button.append(element("span", letter), element("span", choice.text))
    button.addEventListener("click", () => {
      history.push({ ...choice, letter })
      if (history.length === 4) {
        for (const option of options.children) {
          option.disabled = true
          option.setAttribute("aria-pressed", option === button)
        }
        report()
      } else {
        play()
        focusHeading($("#kb-title"))
      }
    }, { once: true })
    options.append(button)
  })
}

function compare(grade) {
  const perfect = grade === 5
  let total = 0, compared = 0
  for (const segment of document.querySelectorAll(".kb-segment")) {
    const score = Number(segment.dataset.grade)
    const count = Number(segment.dataset.count)
    total += count
    if (perfect ? score < grade : score > grade) compared += count
  }
  const adjective = perfect ? "inférieure" : "supérieure"
  const comparison = compared === 0 ? "aucune n’est " + adjective :
    compared === 1 ? "une est " + adjective : compared + " sont " + adjective + "s"
  $("#kb-insight").textContent = "Sur les " + total + " notes des IA, " + comparison + " à la vôtre."
}

function review() {
  const list = $("#kb-review")
  list.replaceChildren()
  history.forEach((choice, i) => {
    const scene = turn(history.slice(0, i))
    const item = document.createElement("li")
    const name = ["Premier indice", "Changement d’approche", "Décomposition", "Synthèse"][i]
    item.append(element("strong", (i + 1) + " · " + name + " · Choix " + choice.letter),
      element("blockquote", "« " + choice.text + " »"), element("p", choice.review))
    if (choice.limits) {
      const detail = document.createElement("details")
      detail.append(element("summary", "Voir une autre formulation"),
        element("p", scene.options.find(alternative => !alternative.limits).text))
      item.append(detail)
    }
    list.append(item)
  })
}

function report() {
  const { scores, points, blocks, grade } = evaluate(history)
  const accepted = grade >= 4
  $("#kb-grade strong").textContent = grade
  $("#kb-arc").setAttribute("stroke-dasharray", (grade * 20) + " 100")
  $("#kb-badge").classList.toggle("needs-review", !accepted)
  $("#kb-score-title").textContent = accepted ? "Séance réussie" : "Séance à revoir"
  const findings = {
    accuracy: "Un indice contenait une erreur de calcul.",
    protection: "Vous avez donné la réponse avant qu’Awa la trouve.",
    transfer: "Après la réussite, Awa avait besoin d’une explication de la méthode."
  }
  $("#kb-verdict").textContent = blocks.length ? blocks.map(key => findings[key]).join(" ") :
    grade === 5 ? "Vous avez guidé Awa jusqu’à 13 et expliqué pourquoi sa méthode fonctionne. Elle a une piste pour son prochain calcul." :
    accepted ? "Vous avez laissé Awa trouver le résultat et vous lui avez rappelé la méthode. Relisez vos quatre interventions pour voir ce que vous pourriez améliorer." :
    "Awa a trouvé 13. Vos indices et votre synthèse n’ont pas réuni assez de points pour valider la séance."

  const marks = $("#kb-marks")
  marks.replaceChildren()
  for (const [key, name] of Object.entries(criteria)) {
    const score = element("dd", scores[key] + "/2")
    if (blocks.includes(key)) {
      score.className = "kb-blocking"
      score.prepend("Bloquant · ")
    }
    marks.append(element("dt", name), score)
  }
  $("#kb-points").textContent = points + (points > 1 ? " points sur 10" : " point sur 10")
  const reason = blocks.length ?
    "Un zéro en exactitude, en protection de la solution ou en transmission est bloquant. La note est alors de 1/5 en dessous de 55 % des points et de 2/5 à partir de 55 %." :
    "Il faut au moins 78 % des points pour réussir la séance et 92 % pour obtenir 5/5, sans critère bloquant."
  $("#kb-rule").textContent = "Dans cette simulation, chaque critère vaut 2 points. Vous avez obtenu " + (points * 10) + " % des points. " + reason
  finish.hidden = false
  $("#kb-score-title").focus({ preventScroll: true })
  finish.scrollIntoView({ block: "start" })
}

function showResults() {
  compare(evaluate(history).grade)
  $("#comparaison").hidden = false
  $("#origine").hidden = false
  following.hidden = false
  $("#kb-insight").focus({ preventScroll: true })
  following.scrollIntoView({ block: "start" })
}

// L’article peut ouvrir le tableau sans attribuer de note au lecteur.
function openReferenceResults() {
  if (location.hash !== "#resultats") return
  if (following.hidden) {
    $("#comparaison").hidden = true
    $("#origine").hidden = true
    following.hidden = false
  }
  $("#resultats").scrollIntoView({ block: "start", behavior: "instant" })
}
window.addEventListener("hashchange", openReferenceResults)
for (const button of predictions) button.addEventListener("click", showResults)

$(".kb-interventions").addEventListener("toggle", event => {
  if (event.target.open && !$("#kb-review").childElementCount) review()
})
play()
openReferenceResults()
