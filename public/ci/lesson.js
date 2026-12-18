(() => {
  const root = document.getElementById("lesson")
  const base = root.dataset.base
  const icons = {
    home: svg("M3 10 12 3l9 7v11h-6v-8H9v8H3Z"),
    next: svg("M4 12h16m-7-7 7 7-7 7"),
    hear: svg("M3 9h4l5-4v14l-5-4H3Z M16 8a5 5 0 0 1 0 8 M19 5a9 9 0 0 1 0 14"),
    erase: svg("M9 4h13v16H9L2 12Z M12 9l6 6m0-6-6 6"),
    lock: svg("M5 10h14v11H5ZM8 10V6a4 4 0 0 1 8 0v4"),
    check: svg("M4 13l5 5L20 6"),
    maths: svg("M3 6h8M7 2v8M15 6h6M4 15l6 6M4 21l6-6M15 16h6M15 20h6"),
    lecture: svg("M3 4q5-1 9 2 4-3 9-2v15q-5-1-9 2-4-3-9-2ZM12 6v15"),
    pensee: svg("M9 17c0-4-4-4-4-9a7 7 0 0 1 14 0c0 5-4 5-4 9ZM10 21h4M12 17v-6l-2-2m2 2 2-2")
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
  const decorate = (node, mood) => node.insertAdjacentHTML("beforeend", illustration(mood))
  let sequence = 0, keys, data, busy = false
  const cancel = () => window.speechSynthesis?.cancel()
  function speak(text, rate = 0.84) {
    cancel()
    const unavailable = () => {
      const message = div("speech", text)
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
    if (!busy && keys && !e.ctrlKey && !e.altKey && !e.metaKey && keys[e.key] && !(e.key === "Enter" && e.target.tagName === "BUTTON")) {
      e.preventDefault()
      keys[e.key].click()
    }
  })
  function screen(cls) {
    sequence++
    busy = false
    cancel()
    root.replaceChildren()
    root.className = cls
    keys = null
    window.scrollTo(0, 0)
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
    screen("board sheet")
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
    } else if (["2","3"].includes(url.searchParams.get("replay"))) {
      url.searchParams.delete("replay")
      url.searchParams.delete("subject")
    } else return
    history.replaceState(history.state, "", url)
  }
  const replayQuery = replay => [2,3].includes(replay) ? "?replay=" + replay : replay ? "?replay=1" : ""
  function start() {
    const query = new URLSearchParams(window.location.search)
    home({ dialogue: ["2","3"].includes(query.get("replay")) ? query.get("subject") : null, mode: Number(query.get("replay")) })
  }
  async function home({ dialogue, mode } = {}) {
    screen("dashboard")
    if (!dialogue) dialogueRoute(null)
    const page = sequence
    try {
      const result = await api("parcours")
      if (page !== sequence) return
      data = result
      if (dialogue) {
        const eligible = data.demo && data.subjects.some(s => s.key === dialogue && s.completed === s.total)
        if (eligible) return play(dialogue, null, mode)
        dialogueRoute(null)
      }
      const intro = div("intro sheet")
      const title = div("greeting")
      title.append(el("h1", "", "Salut " + data.nickname + " !"), el("p", "", data.recommended ? "On joue à quoi aujourd’hui ?" : "Bravo, tu as terminé tous les niveaux !"))
      intro.append(title)
      decorate(intro, "emerveille")
      root.append(intro, el("h2", "heading", "Ma séance du jour"))
      const subjects = div("subjects")
      for (const s of data.subjects) {
        const card = div("subject sheet " + s.key)
        const row = div("row")
        const icon = div("badge")
        icon.innerHTML = icons[s.key]
        row.append(icon)
        if (data.recommended === s.key) row.append(div("star", "★  Conseil de MEKA"))
        const pos = s.levels.findIndex(u => u.code === s.current)
        const step = pos < 0 ? "Tous les niveaux réussis" : (s.due ? "Rappel" : "Niveau " + (pos + 1)) + " · " + s.levels[pos].title
        const progress = el("progress", "meter")
        progress.max = s.total
        progress.value = s.completed
        progress.setAttribute("aria-label", s.title)
        card.append(row, el("h2", "", s.title), div("chapter", step), progress,
          div("count", s.completed + " sur " + s.total + " niveaux réussis"))
        const action = button(s.current ? "primary" : "soft", s.current ? "Jouer" : "Réviser", () => s.current ? play(s.key) : levels(s))
        action.setAttribute("aria-label", (s.current ? "Jouer en " : "Réviser en ") + s.title)
        action.insertAdjacentHTML("beforeend", icons.next)
        card.append(action)
        if (s.current) {
          const browse = button("all-levels", "Voir les niveaux", () => levels(s))
          browse.setAttribute("aria-label", "Niveaux de " + s.title)
          card.append(browse)
        }
        if (data.demo && s.completed === s.total) {
          const modes = div("workshop-modes")
          for (const [mode, name] of [[true, "Relecture guidée"], [2, "Dialogue"], [3, "Un seul appel"]]) {
            const entry = button("workshop-mode", name, () => play(s.key, null, mode))
            entry.setAttribute("aria-label", name + " · " + s.title)
            modes.append(entry)
          }
          card.append(modes)
        }
        subjects.append(card)
      }
      root.append(subjects)
    } catch (error) { if (page === sequence) errorPage(error) }
  }
  function levels(s) {
    screen("level-list sheet " + s.key)
    const head = div("row")
    head.append(button("round", "Accueil", home, "home"), el("h2", "", s.title), div("tag", s.completed + " / " + s.total))
    root.append(head)
    s.levels.forEach((u, index) => {
      const current = u.code === s.current
      const review = u.passed && !current && s.can_review
      const node = button("level" + (current ? " now" : ""), "", () => play(s.key, review ? u.code : null))
      node.disabled = !current && !review
      const status = div("level-icon")
      status.innerHTML = current ? icons.next : u.passed ? icons.check : icons.lock
      const copy = div("")
      copy.append(div("sub", "Niveau " + (index + 1) + (review ? " · Réviser" : "")), el("strong", "", u.title))
      node.append(copy, status)
      root.append(node)
    })
  }
  async function play(subject, review, replay = false) {
    const page = ++sequence
    if ([2,3].includes(replay)) dialogueRoute(subject, replay)
    try {
      const t = await (review ? api(subject + "/reviser", {unit: review}) : api(subject + replayQuery(replay)))
      if (page === sequence) t.finished ? (replay ? replayEnd(subject, replay) : home()) : exercise(t)
    } catch (e) { if (page === sequence) errorPage(e, subject, replay) }
  }
  function replayEnd(subject, replay) {
    screen("board sheet")
    root.append(el("h2", "", [2,3].includes(replay) ? "Dialogue terminé" : "Relecture terminée"), div("sub", data.nickname + " · " +
      data.subjects.find(s => s.key === subject).title), button("primary", "Accueil", home))
  }
  function header(t) {
    const bar = div("lesson-bar")
    const progress = div("bars")
    if (t.replay) {
      const meter = el("progress", "meter")
      meter.max = t.total
      meter.value = t.index
      meter.setAttribute("aria-label", t.label)
      progress.append(meter)
    } else for (let index = 1; index <= t.total; index++) progress.append(div(index < t.index ? "ok" : index === t.index ? "here" : ""))
    bar.append(button("round", "Accueil", home, "home"), progress, div("part", t.index + " sur " + t.total),
      button("round", "Réécouter", () => speak(t.item.audio || t.item.prompt), "hear"))
    const info = div("lesson-info")
    info.append(div("sub", t.title), div("phase", (t.replay === 3 ? "Un appel · " : "") + t.label + (t.replay ? " · Essai " + t.number : "")))
    root.append(bar, info)
  }
  function workshopHistory(title) {
    const history = el("details", "workshop-history")
    const list = el("ol", "")
    history.hidden = true
    history.append(el("summary", "", title), list)
    function remember(text) {
      const row = el("li", "")
      const voice = button("workshop-earlier", text, () => speak(text))
      voice.insertAdjacentHTML("beforeend", icons.hear)
      row.append(voice)
      list.append(row)
      history.hidden = false
    }
    return { history, remember }
  }
  function previousWorkshop(phrases) {
    if (!phrases?.length) return
    const { history, remember } = workshopHistory("Les conseils de l’essai précédent")
    phrases.forEach(remember)
    root.append(history)
  }
  // The first prediction selected a tool. Only the observation response
  // supplies the words that belong next to the rendered workshop.
  function workshopVoice(parent) {
    const line = div("spoken workshop-voice")
    line.innerHTML = portrait("curieux")
    const content = div("workshop-bubble")
    const message = el("p", "", "MEKA réfléchit…")
    message.setAttribute("role", "status")
    const replay = button("round", "Réécouter MEKA", () => speak(message.textContent), "hear")
    replay.disabled = true
    const { history, remember } = workshopHistory("Revoir les conseils")
    const phrases = []
    content.append(message, replay, history)
    line.append(content)
    const question = parent.querySelector(".question")
    if (question) question.after(line)
    else parent.append(line)
    let latest = -1
    let archived = 0
    function receive(speech, superseded = false) {
      if (!speech?.text || speech.position <= latest) return
      phrases.push(speech.text)
      const skip = superseded && speech.position > 0 && latest >= 0
      while (archived < phrases.length - (skip ? 0 : 1)) remember(phrases[archived++])
      latest = speech.position
      if (skip) return
      message.textContent = speech.text
      replay.disabled = false
    }
    return { phrases, receive, unavailable() {
      if (latest < 0) message.textContent = "La réponse de MEKA n’est pas disponible."
    } }
  }

  // Keep every gesture in order, and ask MEKA to react only to the most
  // recent one in a burst. The display receipt always gets its own reply.
  function workshop(parent, t, tool, id) {
    if (!tool) return () => Promise.resolve()
    const page = sequence
    const voice = workshopVoice(parent)
    const panel = el("section", "workshop " + t.subject)
    panel.setAttribute("aria-label", "Atelier · " + tool.title)
    const info = div("workshop-title")
    info.append(el("h2", "", tool.title), button("round", "Écouter l’atelier", () => speak(tool.description), "hear"))
    const host = div("workshop-content")
    const note = div("workshop-note")
    note.setAttribute("role", "status")
    panel.append(info, el("p", "", tool.description), host, note)
    parent.append(panel)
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
          else if (!head.position) voice.unavailable()
        } catch (error) {
          closed = ["401", "403", "404", "409", "422"].includes(error.message)
          if (!closed && ++failures < 2) continue
          if (live()) {
            voice.unavailable()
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
      if (closed || leaving || !live() || position > 64) return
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
    else queue.push({attempt_id: id, tool: tool.name, event: "affiche", value: null, position: 0})
    try {
      window.CIWorkshops[t.subject](host, tool, emit, speak)
      if (queue.length) flush()
    } catch (error) {
      panel.remove()
      voice.unavailable()
      console.error(error)
    }
    return async () => {
      leaving = true
      clearTimeout(timer)
      timer = null
      if (pending) await pending
      if (queue.length && !closed) await flush()
      return voice.phrases
    }
  }
  function exercise(t, advice = t.advice, previous) {
    screen("board sheet")
    const page = sequence
    const item = t.item
    const numeric = item.ui === "number"
    const guided = ["PRAC","FREE"].includes(t.role)
    const body = div("exercise" + (numeric ? " numeric" : ""))
    const question = div("question")
    const activity = div("activity")
    const spoken = div("spoken")
    const gestures = []
    const started = Date.now()
    header(t)
    const eq = numeric && /^[0-9 ?−+=·]+$/.test(item.prompt) && item.prompt.includes("?")
    const title = el("h1", "prompt", eq ? (item.prompt.includes("·") ? "Il manque quel nombre ?" : "Combien ça fait ?") : item.prompt)
    question.append(title)
    const field = el("output", "number-field")
    if (numeric) {
      const math = div("formula")
      const [left, right] = eq ? item.prompt.split("?") : ["", ""]
      math.append(left.trim(), field, right.trim())
      question.append(math)
    }
    decorate(question, advice ? "curieux" : "fier")
    body.append(question, activity)
    root.append(body)
    if (advice && !t.workshop) {
      spoken.innerHTML = portrait("curieux")
      spoken.append(button("listen", advice, () => speak(advice)))
      question.after(spoken)
    }
    const observed = workshop(body, t, t.workshop, t.attempt_id)
    if (item.audio && t.subject === "lecture") {
      const transcript = el("details", "transcript")
      transcript.append(el("summary", "", "Texte à lire à voix haute"), el("p", "", item.audio))
      root.append(transcript)
    }
    const foot = div("lesson-foot")
    const status = div("status")
    status.setAttribute("role", "status")
    root.append(foot, status)
    previousWorkshop(previous)
    if (guided && t.number < 4) foot.append(button("ask", "Un indice", () => choose(null, {}, true)))
    function choose(answer, trace = {}, help = false) {
      if (busy || page !== sequence) return
      busy = true
      cancel()
      body.inert = true
      foot.inert = true
      spoken.inert = true
      body.classList.add("waiting")
      status.textContent = guided ? "MEKA réfléchit…" : "Un instant…"
      const details = { ...trace, temps_ms: Date.now() - started, ...(gestures.length ? { actions: gestures } : {}) }
      observed().then(async phrases => {
        if (sequence !== page) return
        const result = await api(t.subject + "/reponse" + replayQuery(t.replay),
          { answer, help, turn: t.turn, gestures: details })
        if (sequence !== page) return
        if (result.outcome === "retry") exercise(result.next, result.feedback, phrases)
        else feedback(t, result, phrases)
      }).catch(error => { if (sequence === page) errorPage(error, t.subject, t.replay) })
    }
    const keypad = () => {
      activity.replaceChildren()
      const pad = div("keypad")
      keys = {}
      const update = digit => {
        if (digit === "Backspace") field.value = field.value.slice(0, -1)
        else if (field.value.length < 3) field.value = (field.value === "0" ? "" : field.value) + digit
        if (gestures.length < 60) gestures.push(digit)
        keys.Enter.disabled = keys.Backspace.disabled = !field.value
      }
      for (const digit of [..."123456789","Backspace","0","Enter"]) {
        const submit = digit === "Enter", erase = digit === "Backspace"
        const key = button(submit ? "primary" : "soft", submit ? "Valider" : erase ? "Effacer" : digit,
          () => submit ? choose(field.value) : update(digit), erase ? "erase" : null)
        if (submit) key.insertAdjacentHTML("afterbegin", icons.check)
        key.disabled = submit || erase
        keys[digit] = key
        pad.append(key)
      }
      activity.append(pad)
    }
    if (numeric) {
      if (!t.workshop && t.unit === "M15" && item.scene && t.number > 1 && window.CIExtras.passage) {
        window.CIExtras.passage(activity, item, steps => { gestures.push(...steps); keypad() }, speak, t.number)
      } else keypad()
    } else if (item.ui) window.CIExtras[item.ui](activity, item, choose, speak)
    else {
      const choices = div("choices")
      for (const option of item.options) {
        const row = div("option")
        row.append(button("ci-choice", option, () => choose(option)), button("round", "Écouter " + option, () => speak(option), "hear"))
        choices.append(row)
      }
      activity.append(choices)
    }
  }
  function feedback(t, result, previous) {
    screen("board sheet feedback")
    const page = sequence
    const next = result.next
    const passed = result.correct && t.role === "ASMT" && (next.finished || next.unit !== t.unit)
    const title = passed ? "Niveau réussi !" : result.correct ? "Bien joué !" : result.outcome === "revisit" ? "On reprend ensemble" : "Regarde avec moi"
    const panel = div("celebrate")
    panel.append(el("h1", "", title))
    decorate(panel, passed ? "emerveille" : result.correct ? "fier" : "curieux")
    root.append(panel)
    if (!result.workshop) {
      const message = button("message", result.feedback, () => speak(result.feedback))
      message.insertAdjacentHTML("beforeend", icons.hear)
      root.append(message)
    }
    const observed = workshop(root, t, result.workshop, result.id)
    const proceed = button("primary", next.finished ? "Retour aux matières" : passed ? "Niveau suivant" : "Continuer",
      async () => {
        if (busy || page !== sequence) return
        busy = true
        proceed.disabled = true
        cancel()
        const workshopPanel = root.querySelector(".workshop")
        if (workshopPanel) workshopPanel.inert = true
        await observed()
        if (page !== sequence) return
        next.finished ? (t.replay ? replayEnd(t.subject, t.replay) : home()) : exercise(next)
      })
    proceed.insertAdjacentHTML("beforeend", icons.next)
    root.append(proceed)
    previousWorkshop(previous)
    if (!next.finished) root.append(button("all-levels", "Accueil", home))
  }
  window.addEventListener("pageshow", e => { if (e.persisted) start() })
  start()
})()
