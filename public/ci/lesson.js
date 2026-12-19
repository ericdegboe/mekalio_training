(() => {
  const root = document.getElementById("lesson")
  const base = root.dataset.base
  const icons = {
    back: svg("M20 12H4m7-7-7 7 7 7"),
    next: svg("M4 12h16m-7-7 7 7-7 7"),
    hear: svg("M3 9h4l5-4v14l-5-4H3Z M16 8a5 5 0 0 1 0 8 M19 5a9 9 0 0 1 0 14"),
    erase: svg("M9 4h13v16H9L2 12Z M12 9l6 6m0-6-6 6"),
    lock: svg("M5 10h14v11H5ZM8 10V6a4 4 0 0 1 8 0v4"),
    check: svg("M4 13l5 5L20 6")
  }
  function subjectIcon(subject) {
    const template = document.getElementById("icon-" + subject)
    const icon = template.content.querySelector("svg").cloneNode(true)
    // Crop the wide margins of the landing page art for the compact headers.
    const frames = { maths: "34 -16 332 332", lecture: "48 -2 304 304", pensee: "16 -19 368 368" }
    icon.setAttribute("viewBox", frames[subject])
    return icon
  }
  const el = (tag, cls, text) => {
    const node = document.createElement(tag)
    node.className = cls
    if (text != null) node.textContent = text
    return node
  }
  const div = (cls, text) => el("div", cls, text)
  const button = (cls, label, handler, icon) => {
    const node = el("button", cls, icon ? null : label)
    if (icon) {
      node.setAttribute("aria-label", label)
      node.innerHTML = icons[icon]
    }
    node.type = "button"
    node.addEventListener("click", handler)
    return node
  }
  const coach = document.getElementById("coach")
  const copy = document.getElementById("coach-copy")
  const seed = document.getElementById("seed")
  function guide(title, message, state = "calm", audio = false) {
    coach.dataset.state = state
    const face = state === "partial" ? "retry" : state === "hint" ? "calm" : state
    seed.src = "/ci/portraits/graine-" + face + ".png"
    copy.replaceChildren(el("strong", "", title))
    if (audio && message) {
      const listen = button("listen", message, () => speak(message))
      listen.insertAdjacentHTML("beforeend", icons.hear)
      copy.append(listen)
    } else if (message) copy.append(message)
    copy.scrollTop = 0
  }
  let sequence = 0, keys, data, busy = false
  const cancel = () => window.speechSynthesis?.cancel()
  function speak(text, rate = 0.84) {
    cancel()
    const unavailable = () => {
      const message = div("speech", root.dataset.listening === "yes" ? "Le son est indisponible. Réessaie avec un adulte." : text)
      message.setAttribute("role", "alert")
      root.querySelector(".speech")?.remove()
      root.prepend(message)
    }
    if (!window.speechSynthesis) return unavailable()
    const voice = new SpeechSynthesisUtterance(text)
    const page = sequence
    voice.lang = "fr-FR"
    voice.rate = rate
    voice.onerror = event => {
      if (page === sequence && !["canceled", "interrupted"].includes(event.error)) unavailable()
    }
    window.speechSynthesis.speak(voice)
  }
  window.addEventListener("pagehide", cancel)
  document.addEventListener("keydown", e => {
    if (!busy && keys && !e.ctrlKey && !e.altKey && !e.metaKey && keys[e.key] && !(e.key === "Enter" && ["BUTTON", "SUMMARY"].includes(e.target.tagName))) {
      e.preventDefault()
      keys[e.key].click()
    }
  })
  function screen(cls, subject = "") {
    sequence++
    busy = false
    cancel()
    root.replaceChildren()
    root.className = cls
    root.dataset.subject = coach.dataset.subject = subject
    keys = null
    root.scrollTop = 0
    copy.inert = false
    guide("Je suis là.", "On avance à ton rythme.")
  }
  async function api(url, post) {
    const options = { headers: { Accept: "application/json" }, cache: "no-store" }
    if (post) {
      options.method = "POST"
      options.headers["X-CSRF-Token"] = document.querySelector('meta[name="csrf-token"]').content
      options.headers["Content-Type"] = "application/json"
      options.body = JSON.stringify(post)
    }
    const response = await fetch(base + "/" + url, options)
    if (response.status === 401) window.location.assign("/app")
    if (!response.ok) throw new Error(String(response.status))
    return response.json()
  }
  function errorPage(error, subject, replay = false) {
    screen("board sheet", subject)
    const title = error.message === "409" ? "Ta séance a changé." : "Retrouvons ta séance."
    root.append(el("h2", "", title), div("sub", "Vérifie la connexion. On reprend au dernier exercice enregistré."),
      button("primary", "Reprendre", () => subject ? play(subject, null, replay) : home()), button("soft", "Accueil", home))
  }
  // Keep the dialogue route local to this tab, including on a browser reload.
  function dialogueRoute(subject, mode) {
    const url = new URL(window.location.href)
    if (subject) {
      url.searchParams.set("replay", String(mode))
      url.searchParams.set("subject", subject)
    } else if (["2","3","4","5","6","7"].includes(url.searchParams.get("replay"))) {
      url.searchParams.delete("replay")
      url.searchParams.delete("subject")
    } else return
    history.replaceState(history.state, "", url)
  }
  const replayQuery = replay => [2,3,4,5,6,7].includes(replay) ? "?replay=" + replay : replay ? "?replay=1" : ""
  function start() {
    // Only the authenticated, server-rendered preview can opt into this series.
    if (root.dataset.exampleSeries) {
      screen("course", "maths")
      const nav = div("course-nav")
      const back = button("course-back", "Mes matières", () => location.assign(base))
      back.insertAdjacentHTML("afterbegin", icons.back)
      nav.append(back, el("span", "tag", "Aperçu interne"))
      const body = div("course-body")
      root.append(nav, body)
      return window.CIPractice({
        body, unit: {title:"Atelier du CM2"}, api, guide, el, div, button, icons,
        path: "programme/" + encodeURIComponent(root.dataset.exampleSeries) + "/pratique"
      })
    }
    if (window.CIExample) return exercise(window.CIExample.start)
    const query = new URLSearchParams(window.location.search)
    home({ dialogue: ["2","3","4","5","6","7"].includes(query.get("replay")) ? query.get("subject") : null, mode: Number(query.get("replay")) })
  }
  const programme = window.CIProgramme({root, el, div, button, icons, subjectIcon, screen, guide, home, play, api})
  async function home({ dialogue, mode } = {}) {
    screen("dashboard")
    if (!dialogue) dialogueRoute(null)
    const page = sequence
    try {
      const [result, catalogue] = await Promise.all([api("parcours"), dialogue ? null : api("programme")])
      if (page !== sequence) return
      data = result
      if (dialogue) {
        const eligible = data.demo && data.subjects.some(s => s.key === dialogue && s.completed === s.total)
        if (eligible) return play(dialogue, null, mode)
        return home()
      }
      programme.show(data, catalogue)
    } catch (error) { if (page === sequence) errorPage(error) }
  }
  async function play(subject, review, replay = false) {
    const page = ++sequence
    if ([2,3,4,5,6,7].includes(replay)) dialogueRoute(subject, replay)
    try {
      const t = await (review ? api(subject + "/reviser", {unit: review}) : api(subject + replayQuery(replay)))
      if (page === sequence) t.finished ? (replay ? replayEnd(subject, replay) : home()) : exercise(t)
    } catch (e) { if (page === sequence) errorPage(e, subject, replay) }
  }
  function replayEnd(subject, replay) {
    screen("board sheet", subject)
    root.append(el("h2", "", [2,3,4,5,6,7].includes(replay) ? "Dialogue terminé" : "Relecture terminée"), div("sub", data.nickname + " · " +
      data.subjects.find(s => s.key === subject).title), button("primary", "Accueil", home))
  }
  function header(t) {
    const bar = div("lesson-bar")
    const back = button("home", "Accueil", () => {
      if (window.CIExample) location.assign(base)
      else home()
    }, "back")
    bar.append(back)
    if (window.CIExample) bar.append(div("sub", "Aperçu sans IA"))
    if (t.replay) bar.append(div("sub", t.label + " · Essai " + (t.answer_number || t.number) + " · " + t.index + " / " + t.total))
    root.append(bar)
    return bar
  }

  // Keep a single current instruction at the seed. In comparison runs the
  // reviewer can also listen again to every delivered observation on this turn.
  function workshopVoice(instruction, history) {
    let latest = -1
    const line = button("coach-sentence", instruction, () => speak(line.textContent))
    line.setAttribute("aria-label", "Écouter : " + instruction)
    copy.replaceChildren(line)
    return {
      receive(speech, superseded) {
        if (!speech?.text || speech.position <= latest) return
        if (history) {
          history.hidden = false
          history.append(button("listen", speech.text, () => speak(speech.text)))
        }
        const skip = superseded && speech.position > 0 && latest >= 0
        latest = speech.position
        if (skip || !line.isConnected) return
        line.textContent = speech.text
        line.setAttribute("aria-label", "Écouter : " + speech.text)
        copy.scrollTop = 0
      }
    }
  }

  // This is a worked example. Stepping through it never submits an answer.
  function demonstration(host, plan, answer, emit) {
    const figure = div("worked-example")
    const line = div("worked-line")
    line.setAttribute("aria-live", "polite")
    const builds = div("worked-steps")
    let index = 0
    function draw() {
      const last = index === plan.steps.length - 1
      figure.replaceChildren()
      if (plan.family === "box") {
        const ten = div("worked-ten")
        for (let n = 0; n < 10; n++) ten.append(el("span", n >= plan.a ? "added" : "", "🥭"))
        figure.append(ten, div("worked-rest", "🥭".repeat(plan.b + plan.a - 10)))
      } else if (plan.family === "track") {
        for (const n of plan.points.slice(0, index + 2)) {
          if (figure.childElementCount) figure.append(el("span", "", "→"))
          figure.append(el("b", "", n))
        }
      } else if (plan.family === "letters") {
        figure.append(plan.before, el("b", "", index ? plan.group : "…"), plan.after)
      } else if (plan.family === "detail") {
        plan.objects.forEach((o, i) => figure.append(el(last && i === plan.index ? "b" : "span", "", o + plan.marks[i])))
      } else if (plan.cards) {
        plan.cards.forEach(c => figure.append(el(last && c === answer ? "b" : "span", "", c)))
      } else if (last) figure.append(el("b", "", answer))
      line.textContent = plan.steps[index]
      builds.replaceChildren(...plan.steps.slice(0, index).map(s => div("", s)))
      advance.textContent = last ? "Revoir les étapes" : "Étape suivante"
    }
    const advance = button("soft", "", () => {
      index = (index + 1) % plan.steps.length
      emit("etape_demo", index + 1)
      draw()
      if (index === plan.steps.length - 1) root.querySelector(".feedback-next").disabled = false
    })
    host.append(figure, builds, line, advance)
    draw()
  }

  function workshop(parent, t, tool, id, retained) {
    const history = t.replay && el("details", "review-speech")
    if (history) {
      history.hidden = true
      history.append(el("summary", "", "Revoir les conseils"))
      root.append(history)
    }
    const voice = workshopVoice(id ? "MEKA réfléchit…" : tool.plan?.summary || tool.description, history)
    const panel = el("section", "workshop " + t.subject)
    panel.setAttribute("aria-label", tool.title)
    if (tool.plan) retained = null
    const material = retained || {host: div("workshop-content")}
    const host = material.host
    const note = div("workshop-note")
    note.setAttribute("role", "status")
    panel.append(host, note)
    parent.append(panel)
    const page = sequence
    const live = () => page === sequence && panel.isConnected
    // A demonstration is a new stream, even if a previous retry had a tool.
    const count = id === t.attempt_id ? (t.observation_count || 0) : 0
    let position = count || 1
    const queue = []
    let pending, timer, closed = false, leaving = false
    async function send() {
      let failures = 0
      while (queue.length && !closed) {
        const head = queue[0]
        if (head.position && timer && queue.length === 1) break
        // Keep the request identical on retry, including after a lost receipt.
        head.silent ??= head.position !== 0 && queue.length > 1
        try {
          const reply = await api(t.subject + "/atelier", head)
          queue.shift()
          failures = 0
          if (!live()) continue
          note.textContent = ""
          if (reply.speech?.position === head.position) voice.receive(reply.speech, queue.length > 0)
          else if (!head.position) voice.receive({position: 0, text: "La réponse de MEKA est indisponible."})
        } catch (error) {
          closed = ["401", "403", "404", "409", "422"].includes(error.message)
          if (!closed && ++failures < 2) continue
          if (live()) {
            if (!head.position) voice.receive({position: 0, text: "La réponse de MEKA est indisponible."})
            note.textContent = "Ce geste n’a pas pu être enregistré."
          }
          return
        }
      }
    }
    function flush() {
      if (!pending) pending = send().finally(() => { pending = null })
      return pending
    }
    function emit(event, value = null) {
      if (!id || closed || leaving || !live() || position > 64) return
      const record = {attempt_id: id, tool: tool.name, event, value, position}
      if (count && position === count) record.resume = true
      position++
      queue.push(record)
      clearTimeout(timer)
      timer = setTimeout(() => {
        timer = null
        flush()
      }, 180)
      if (queue.length > 1) flush()
    }
    // Restore the persisted reply directly. If a reload interrupted the
    // initial reply, the original display receipt is idempotent at position 0.
    if (count && t.speech?.text && t.speech.position < count) voice.receive(t.speech)
    else if (id) queue.push({attempt_id: id, tool: tool.name, event: "affiche", value: null, position: 0})
    try {
      material.forward = emit
      if (tool.plan) demonstration(host, tool.plan, tool.answer, emit)
      else if (!retained) {
        window.CIWorkshops[t.subject](host, tool, (...args) => material.forward(...args), speak, t.item)
      } else if (tool.reveal) {
        host.inert = true
        for (const tip of host.querySelectorAll(".mt-footer,.mt-rest")) tip.hidden = true
        const d = tool.data
        const solution = d.mode === "bridge"
          ? d.a + " + " + (10 - d.a) + " = 10 · 10 + " + (d.a + d.b - 10) + " = " + tool.answer
          : d.card ? d.card.replace("?", tool.answer) : t.item.prompt + " " + tool.answer
        host.before(el("p", "mt-demo", solution))
      }
      if (queue.length) flush()
    } catch (error) {
      panel.remove()
      console.error(error)
    }
    const close = async () => {
      leaving = true
      clearTimeout(timer)
      timer = null
      if (pending) await pending
      if (queue.length && !closed) await flush()
    }
    close.material = material
    return close
  }
  function questionFor(item, solved) {
    const question = div("question")
    const numeric = item.ui === "number"
    const eq = numeric && /^[0-9 ?−+=·]+$/.test(item.prompt) && item.prompt.includes("?")
    const prompt = eq && solved !== null ? (item.prompt.includes("·") ? "Il manque quel nombre ?" : "Combien ça fait ?") : item.prompt
    const title = el("h1", "prompt")
    title.append(button("round", "Réécouter", () => speak(item.audio || item.prompt), "hear"), el("span", "", prompt.replaceAll("a-t-il", "a‑t‑il")))
    question.append(title)
    const field = el("output", "number-field", solved)
    field.setAttribute("aria-label", "Ta réponse")
    if (numeric && solved !== null) {
      const math = div("formula")
      const [left, right] = eq ? item.prompt.split("?") : ["", ""]
      math.append(left.trim(), field, right.trim())
      question.append(math)
    } else if (solved) question.append(div("solution", solved))
    if (solved) question.lastChild.insertAdjacentHTML("beforeend", icons.check)
    return { question, field, eq }
  }
  // A visual restatement of the question, separate from the mutable bars.
  function storyReference(question, prompt) {
    const amounts = prompt.match(/\d+/g)?.map(Number)
    if (amounts?.length !== 2) return
    const [total, visible] = amounts
    if (total > 20 || visible < 1 || visible >= total) return
    const wrapper = div("mt-root story-reference")
    const figure = div("mt-parts")
    figure.style.setProperty("--tiles", total)
    figure.style.setProperty("--visible", visible)
    figure.append(div("mt-whole", total + " mangues"))
    for (let i = 0; i < total; i++) figure.append(div(i < visible ? "mt-tile filled" : "mt-tile"))
    figure.append(div("mt-known", visible + " sur la table"), div("mt-unknown", "? dans le sac"))
    wrapper.append(figure)
    question.append(wrapper)
  }
  function exercise(t, advice = t.advice, retained) {
    const item = t.item
    root.dataset.listening = item.audio_only ? "yes" : "no"
    screen("board sheet", t.subject)
    const page = sequence
    const numeric = item.ui === "number"
    const body = div("exercise" + (numeric ? " numeric" : ""))
    const { question, field, eq } = questionFor(item)
    const activity = div("activity")
    const gestures = []
    const started = Date.now()
    const bar = header(t)
    const canAsk = ["PRAC", "FREE"].includes(t.role) && t.number < (!t.replay || [4,5,6,7].includes(t.replay) ? 8 : 4)
    if (canAsk) {
      const menu = el("details", "lesson-help")
      const toggle = el("summary", "", "?")
      toggle.setAttribute("aria-label", "Aide")
      const actions = div("help-actions")
      menu.addEventListener("keydown", e => {
        if (e.key === "Escape") { menu.open = false; toggle.focus() }
      })
      actions.append(button("soft", "Un indice", () => choose(null, {}, true)))
      if (t.vary) actions.append(button("soft", "Essayer autrement", () => choose(null, {}, true, true)))
      menu.append(toggle, actions)
      bar.append(menu)
    }
    body.append(question, activity)
    root.append(body)

    let observed, receipts
    async function choose(answer, trace = {}, help = false, change = false) {
      if (busy || page !== sequence) return
      busy = true
      cancel()
      body.inert = true
      bar.inert = true
      copy.inert = true
      guide("Un instant…")
      const details = { ...trace, temps_ms: Date.now() - started, ...(gestures.length ? { actions: gestures } : {}) }
      try {
        await (receipts || observed?.())
        if (sequence !== page) return
        const result = window.CIExample
          ? window.CIExample.answer(answer)
          : await api(t.subject + "/reponse" + replayQuery(t.replay), {answer, help, change, turn: t.turn, gestures: details})
        if (sequence !== page) return
        const same = result.carry && result.carry === t.attempt_id ? observed?.material : null
        if (result.outcome === "retry") exercise(result.next, result.feedback, same)
        else feedback(t, result, same, answer)
      } catch (error) {
        if (sequence === page) errorPage(error, t.subject, t.replay)
      }
    }
    const keypad = () => {
      const pad = div("keypad")
      keys = {}
      const update = digit => {
        const wasEmpty = !field.value
        if (digit === "Backspace") field.value = field.value.slice(0, -1)
        else if (field.value.length < 3) field.value = (field.value === "0" ? "" : field.value) + digit
        if (gestures.length < 60) gestures.push(digit)
        keys.Enter.disabled = keys.Backspace.disabled = !field.value
        if (wasEmpty !== !field.value) guide(field.value ? "Appuie sur ✓ pour vérifier." : "À toi de jouer !")
      }
      for (const digit of [..."123456789","Backspace","0","Enter"]) {
        const submit = digit === "Enter", erase = digit === "Backspace"
        const key = button(submit ? "primary" : "soft", submit ? "Valider" : erase ? "Effacer" : digit,
          () => submit ? choose(field.value) : update(digit), erase ? "erase" : submit ? "check" : null)
        key.disabled = submit || erase
        keys[digit] = key
        pad.append(key)
      }
      activity.append(pad)
    }
    function respond() {
      if (page !== sequence) return
      cancel()
      activity.replaceChildren()
      question.hidden = false
      question.querySelector(".story-reference")?.remove()
      if (numeric) {
        field.closest(".formula").hidden = false
        keypad()
      } else if (item.ui) {
        window.CIExtras[item.ui](activity, item, choose, speak, {guided: !!t.workshop})
        const narrator = activity.querySelector(".lr-narrator")
        if (narrator) {
          narrator.className = "round"
          narrator.querySelector(".lr-sound-label").remove()
          question.querySelector(".prompt button").replaceWith(narrator)
        }
      } else {
        const choices = div("choices")
        for (const option of item.options) {
          const row = div("option")
          row.append(button("ci-choice", option, () => choose(option)), button("round", "Écouter " + option, () => speak(option), "hear"))
          choices.append(row)
        }
        activity.append(choices)
      }
      if (item.audio && !item.audio_only && t.subject === "lecture") {
        const transcript = el("details", "transcript")
        transcript.append(el("summary", "", "Texte à lire à voix haute"), el("p", "", item.audio))
        root.append(transcript)
      }
      if (!t.workshop && advice) guide("Essaie encore.", advice, t.retry_state || "retry", true)
      else guide(item.audio_only ? "Écoute bien avant de répondre." : "À toi de jouer !")
      root.scrollTop = 0
    }

    if (t.workshop) {
      const spatial = item.scene?.type === "space"
      // The position workshop has its own gesture. Do not ask for a fruit
      // while the active targets are places for the ball.
      if (spatial) question.hidden = true
      if (numeric && !eq) field.closest(".formula").hidden = true
      if (!t.replay && t.workshop.name === "diagramme_barres" && t.workshop.data.topic === "M20.2") {
        storyReference(question, item.prompt)
      }
      guide("", null, t.retry_state === "partial" ? "partial" : "calm")
      observed = workshop(activity, t, t.workshop, t.attempt_id, retained)
      if (!activity.querySelector(".workshop")) {
        receipts = observed()
        return respond()
      }
      const ready = button("primary ready", spatial ? "Répondre à la question" : "J’ai trouvé", async () => {
        // Finish the current observation before detaching its visible material.
        ready.disabled = true
        activity.querySelector(".workshop").inert = true
        receipts = observed()
        await receipts
        if (!busy && page === sequence) respond()
      })
      if (!spatial) ready.insertAdjacentHTML("beforeend", icons.next)
      activity.append(ready)
    } else if (numeric && t.unit === "M15" && item.scene && t.number > 1 && window.CIExtras.passage) {
      window.CIExtras.passage(activity, item, steps => { gestures.push(...steps); respond() }, speak, t.number)
    } else respond()
  }
  function feedback(t, result, retained, answer) {
    screen("board sheet feedback", t.subject)
    const page = sequence
    const next = result.next
    const passed = result.correct && t.role === "ASMT" && (next.finished || next.unit !== t.unit)
    const title = passed ? "Niveau réussi !" : result.correct ? "Bravo !" : result.outcome === "revisit" ? "On reprend ensemble." : "Regarde avec moi."
    header(t)
    const solved = result.correct && !t.item.audio_only ? answer : null
    const spatialAnswer = t.item.scene?.type === "space" && solved
    const { question } = questionFor(t.item, spatialAnswer ? null : solved)
    let observed
    if (spatialAnswer) {
      const body = div("exercise")
      const activity = div("activity")
      body.append(question, activity)
      root.append(body)
      window.CIExtras.maths(activity, t.item, null, speak, {solved: spatialAnswer})
    } else root.append(question)
    guide(title, result.workshop ? null : result.feedback, result.correct ? "joy" : "retry", true)
    if (result.workshop) observed = workshop(root, t, result.workshop, result.id, retained)
    const proceed = button("primary", window.CIExample ? "Recommencer" : next.finished ? "Retour aux matières" : passed ? "Niveau suivant" : "Continuer",
      async () => {
        if (busy || page !== sequence) return
        busy = true
        proceed.disabled = true
        cancel()
        const workshopPanel = root.querySelector(".workshop")
        if (workshopPanel) workshopPanel.inert = true
        if (observed) await observed()
        if (page !== sequence) return
        if (window.CIExample) return start()
        next.finished ? (t.replay ? replayEnd(t.subject, t.replay) : home()) : exercise(next)
      })
    proceed.insertAdjacentHTML("beforeend", icons.next)
    proceed.classList.add("feedback-next")
    if (result.workshop?.plan?.steps.length > 1 && root.querySelector(".worked-line")) proceed.disabled = true
    root.append(proceed)
  }
  window.addEventListener("pageshow", e => { if (e.persisted) start() })
  start()
})()
