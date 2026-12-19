window.CIProgramme = ({root, el, div, button, icons, subjectIcon, screen, guide, home, play, api}) => {
  let data, grades, grade, highest, passed
  const byId = new Map()
  const levelOf = entry => entry.subject.levels.find(level => "CI-" + level.code === entry.unit.id)
  const done = unit => passed.has(unit.id)
  function show(overview, catalogue) {
    data = overview
    grades = catalogue.grades
    passed = new Set(catalogue.passed)
    const current = grades.find(year => year.current)
    const promoted = highest && highest.key !== current.key
    grade = !promoted && grades.find(year => !year.locked && year.key === grade?.key) || current
    highest = current
    byId.clear()
    for (const subject of data.subjects) {
      for (const level of subject.levels) if (level.passed) passed.add("CI-" + level.code)
      for (const year of grades.filter(g => !g.locked)) {
        year.subjects[subject.key].forEach((unit, index) => byId.set(unit.id, {year, subject, unit, index}))
      }
    }
    dashboard()
    if (promoted) guide("Bravo " + data.nickname + " !", "Tu peux maintenant commencer le " + highest.label + ".", "joy")
  }
  function action(label, handler, cls = "programme-action") {
    const node = button(cls, label, handler)
    node.insertAdjacentHTML("beforeend", icons.next)
    return node
  }
  function dialog(title, subject, content) {
    const box = el("dialog", "programme-dialog")
    box.dataset.subject = subject.key
    box.setAttribute("aria-label", title)
    const head = div("row")
    const close = button("close-dialog", "×", () => box.close())
    close.setAttribute("aria-label", "Fermer")
    head.append(el("h2", "", title), close)
    box.append(head, content(() => box.close()))
    root.append(box)
    box.addEventListener("close", () => box.remove(), {once:true})
    box.showModal()
  }
  function modes(subject) {
    dialog("Démos · " + subject.title, subject, close => {
      const list = div("workshop-modes")
      const options = [[true, "Relecture guidée"], [2, "Dialogue"], [3, "Un seul appel"], [4, "Pilote mémoire"], [5, "Mémoire v2"]]
      if (data.targeted?.includes(subject.key)) options.push([6, "Relecture ciblée"], [7, "Gemma 4 E4B"])
      for (const [mode, name] of options) {
        list.append(button("workshop-mode", name, () => { close(); play(subject.key, null, mode) }))
      }
      return list
    })
  }
  function chooseGrade() {
    dialog("Du CI au CM2", {key:""}, close => {
      const panel = div("grade-panel")
      const grid = div("grade-grid")
      for (const year of grades) {
        const option = button("grade-option", "", () => {
          close()
          grade = year
          dashboard()
          root.querySelector(".choose-grade").focus({preventScroll:true})
        })
        option.disabled = !!year.locked
        option.setAttribute("aria-pressed", String(year === grade))
        option.append(el("b", "", year.label), el("span", "", year.ages))
        if (year.locked) {
          option.insertAdjacentHTML("beforeend", icons.lock)
          option.setAttribute("aria-label", year.label + " · " + year.ages + " · À débloquer")
        }
        grid.append(option)
      }
      panel.append(div("sub", "Âges indicatifs"), grid)
      const next = grades.find(year => year.locked)
      if (next) panel.append(el("p", "sub", "Termine les trois matières du " + highest.label + " pour ouvrir le " + next.label + "."))
      return panel
    })
  }

  function dashboard() {
    screen("dashboard")
    const top = div("primary-intro")
    const choose = button("choose-grade", grade.label + " · " + grade.ages, chooseGrade)
    choose.insertAdjacentHTML("beforeend", svg("m6 9 6 6 6-6"))
    choose.setAttribute("aria-haspopup", "dialog")
    top.append(el("h1", "", "Mon primaire"), choose)
    const cards = div("subjects arrive")
    for (const subject of data.subjects) cards.append(subjectCard(subject))
    root.append(top, cards)
    const last = grades.at(-1)
    if (grade !== highest) guide("On révise ?", "Tu peux revenir au " + highest.label + " quand tu veux.")
    else if (last === grade && Object.values(last.subjects).flat().every(done)) guide("Bravo " + data.nickname + " !", "Tu as terminé le CM2.", "joy")
    else guide("Bonjour " + data.nickname + " !", "Par quoi veux-tu commencer ?")
  }

  function subjectCard(subject) {
    const card = el("article", "subject sheet " + subject.key)
    card.dataset.subject = subject.key
    const units = grade.subjects[subject.key]
    const ci = grade.key === "CI"
    const count = units.filter(done).length
    const current = (ci && units.find(u => u.id === "CI-" + subject.current)) || units.find(u => !done(u))
    const entry = byId.get((current || units[0]).id)
    const title = el("h2", "subject-title")
    const browse = button("browse-subject", subject.title, () => contents(entry))
    browse.setAttribute("aria-haspopup", "dialog")
    browse.title = "Voir le programme"
    browse.setAttribute("aria-label", "Programme de " + subject.title)
    title.append(subjectIcon(subject.key), browse)
    if (ci && data.demo && count === units.length) {
      const more = button("demo-options", "•••", () => modes(subject))
      more.setAttribute("aria-label", "Modes de démonstration · " + subject.title)
      more.title = "Modes de démo"
      title.append(more)
    }
    card.append(title)
    if (current) card.append(div("subject-info", current.title))
    const stats = div("subject-progress")
    const bar = el("progress", "meter")
    bar.max = units.length
    bar.value = count
    bar.setAttribute("aria-label", subject.title)
    stats.append(bar, div("count", count + " / " + units.length))
    const actions = div("subject-actions")
    const label = !current ? "Réviser" : ci && subject.due ? "Revoir" : count ? "Continuer" : "Commencer"
    const start = action(label, () => {
      if (!current) return contents(entry)
      if (ci) return play(subject.key)
      course(entry)
    }, "primary")
    start.setAttribute("aria-label", label + " en " + subject.title)
    actions.append(start)
    card.append(stats, actions)
    return card
  }

  function contents(entry) {
    const {year, subject, index} = entry
    const units = year.subjects[subject.key]
    dialog(subject.title + " · " + year.label, subject, close => {
      const list = div("notions")
      function draw(start) {
        const end = Math.min(start + 5, units.length)
        const head = div("notions-head")
        const prev = button("page-prev", "Notions précédentes", () => draw(start - 5), "next")
        const next = button("page-next", "Notions suivantes", () => draw(end), "next")
        prev.disabled = start === 0
        next.disabled = end === units.length
        head.append(div("sub", (start + 1) + "–" + end + " sur " + units.length), prev, next)
        list.replaceChildren(head)
        for (let i = start; i < end; i++) {
          const unit = units[i]
          const row = button("notion-row", "", () => {
            close()
            course(byId.get(unit.id))
          })
          row.setAttribute("aria-current", String(index === i))
          row.append(el("b", "", String(i + 1).padStart(2, "0")), el("span", "", unit.title))
          if (done(unit)) {
            row.insertAdjacentHTML("beforeend", icons.check)
            row.setAttribute("aria-label", unit.title + " · Acquis")
          }
          list.append(row)
        }
      }
      draw(Math.floor(index / 5) * 5)
      return list
    })
  }

  function bases(entry) {
    dialog("Revoir les bases", entry.subject, close => {
      const links = div("basis-list")
      for (const id of entry.unit.prerequis) {
        const target = byId.get(id)
        if (!target) continue
        const link = button("notion-row", "", () => {
          close()
          dialog(target.unit.title, target.subject, finish => {
            const note = div("basis-note")
            note.append(el("p", "", target.unit.institutionnalisation), el("p", "", target.unit.methode),
              action("Retour à l’exercice", finish))
            return note
          })
        })
        link.append(el("b", "", target.year.label), el("span", "", target.unit.title))
        links.append(link)
      }
      return links
    })
  }

  async function course(entry, assessment = false) {
    const {year, subject, unit, index} = entry
    screen("course", subject.key)
    const units = year.subjects[subject.key]
    const nav = div("course-nav")
    const back = button("course-back", "", home)
    back.insertAdjacentHTML("afterbegin", svg("M20 12H4m7-7-7 7 7 7"))
    back.append(subject.title)
    back.setAttribute("aria-label", "Mes matières")
    const list = button("choose-grade", year.label + " · " + (index + 1) + " / " + units.length, () => contents(entry))
    list.insertAdjacentHTML("beforeend", svg("m6 9 6 6 6-6"))
    list.setAttribute("aria-label", "Programme de " + subject.title + " · " + year.label)
    nav.append(back, list)
    const body = div("course-body")
    root.append(nav, body)
    const actions = div("notion-actions")
    const level = levelOf(entry)
    if (year.key === "CI") {
      const current = level.code === subject.current
      const review = level.passed && !current && subject.can_review
      body.append(el("h1", "", unit.title), el("p", "", unit.institutionnalisation))
      if (current || review) actions.append(action(review ? "Réviser" : "Commencer", () => play(subject.key, review ? level.code : null)))
      else if (subject.current) actions.append(action("Reprendre ma séance", () => play(subject.key)))
      guide("À retenir", unit.methode)
      body.append(actions)
    } else {
      const path = "programme/" + encodeURIComponent(unit.id)
      if (!assessment) {
        return window.CIPractice({
          body, unit, api, path: path + "/pratique", guide, el, div, button, icons,
          check: () => course(entry, true),
          review: unit.prerequis.some(id => byId.has(id)) ? () => bases(entry) : null
        })
      }
      const train = () => button("basis-link", "Retour à l’entraînement", () => course(entry))
      nav.after(div("practice-mode", "Vérification des acquis"))
      try {
        const check = await api(path)
        if (!body.isConnected) return
        const prompt = el("h1", "", check.question)
        const answers = div("check-answers")
        guide("À toi de jouer !")
        for (const choice of check.choices) {
          const option = button("check-option", choice, async () => {
            if (answers.inert) return
            answers.inert = true
            try {
              const result = await api(path, {answer: choice})
              if (!body.isConnected) return
              if (!result.correct) {
                option.classList.add("retry")
                answers.inert = false
                guide("Essaie encore.", unit.methode, "retry", true)
                if (!actions.childElementCount && unit.prerequis.some(id => byId.has(id))) {
                  actions.append(button("basis-link", "Revoir les bases", () => bases(entry)))
                }
                return
              }
              option.classList.add("right")
              passed.add(unit.id)
              const next = units.slice(index + 1).concat(units.slice(0, index)).find(u => !done(u))
              const opened = grades.find(g => g.key === result.unlocked)
              const message = opened ? "Tu as débloqué le " + opened.label + " !" : next ? unit.institutionnalisation : "Tu as terminé cette matière !"
              guide("Bravo !", message, "joy")
              actions.replaceChildren(action(opened ? "Découvrir le " + opened.label : next ? "Continuer" : "Mes matières",
                () => next ? course(byId.get(next.id)) : home()))
              actions.firstChild.focus({preventScroll:true})
            } catch {
              if (!body.isConnected) return
              answers.inert = false
              guide("Réessaie.", "Ta réponse n’a pas pu être confirmée.")
            }
          })
          answers.append(option)
        }
        body.append(prompt, answers, actions, train())
      } catch {
        if (!body.isConnected) return
        guide("Vérifie ta connexion.", "On peut réessayer.")
        body.append(action("Réessayer", () => course(entry, true)), train())
        return
      }
    }
    if (level && unit.prerequis.some(id => byId.has(id))) actions.append(button("basis-link", "Revoir les bases", () => bases(entry)))
  }
  return {show}
}
