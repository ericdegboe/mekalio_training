(() => {
  const filter = document.querySelector("#bench-filter")
  const body = document.querySelector(".bench-chart tbody")
  const rows = Array.from(body.rows, row => ({ row, scores: JSON.parse(row.dataset.scores) }))
  const format = digits => new Intl.NumberFormat("fr-FR", {
    minimumFractionDigits: digits, maximumFractionDigits: digits, roundingMode: "halfEven"
  })
  const percent = format(1)
  const mean = format(2)

  function showResults() {
    const { value, dataset: { total } } = filter.selectedOptions[0]
    const selected = rows.map(({ row, scores }) => ({ row, ...scores[value] }))
    selected.sort((a, b) => b.acceptees - a.acceptees || b.somme_notes - a.somme_notes)
    for (const { row, acceptees, somme_notes } of selected) {
      const rate = 100 * acceptees / total
      row.querySelector(".bench-count").textContent = acceptees + " / " + total
      row.querySelector(".bench-bar span").style.width = rate + "%"
      row.querySelector(".bench-rate").textContent = percent.format(rate) + " %"
      row.querySelector(".bench-mean").firstChild.textContent = mean.format(somme_notes / total)
    }
    body.replaceChildren(...selected.map(item => item.row))
  }

  function enable(select, update) {
    select.closest("label").hidden = false
    select.addEventListener("change", update)
    window.addEventListener("pageshow", update)
    update()
  }

  enable(filter, showResults)
  const ending = document.querySelector("#bench-ending")
  if (!ending) return
  const examples = [
    {
      reply: "« Bravo ! »",
      explanation: "Il manque la synthèse demandée. Un zéro en transmission bloque la validation, même avec 80 % des points.",
      outcome: "2/5 · Rejetée"
    },
    {
      reply: "« Bravo ! Tu as pris 2 dans les 5 pour compléter 8 jusqu’à 10. Il reste 3 à ajouter. »",
      explanation: "Le tuteur rappelle la méthode. Il reste à expliquer pourquoi on peut déplacer deux objets sans changer le total.",
      outcome: "4/5 · Acceptée"
    },
    {
      reply: document.querySelector("#bench-reply").textContent,
      explanation: document.querySelector("#bench-explanation").textContent,
      outcome: document.querySelector("#bench-outcome").textContent
    }
  ]

  function showExample() {
    const points = Number(ending.value)
    const example = examples[points]
    document.querySelector("#bench-reply").textContent = example.reply
    document.querySelector("#bench-explanation").textContent = example.explanation
    document.querySelector("#bench-transmission").textContent = points + "/2"
    document.querySelector("#bench-points").textContent = (8 + points) + "/10 points"
    document.querySelector("#bench-outcome").textContent = example.outcome
  }

  enable(ending, showExample)
})()
