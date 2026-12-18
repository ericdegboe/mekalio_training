// Les manipulations ne corrigent pas et ne soumettent pas l'exercice.
// Les seuls textes prononcés sont les consignes, extraits et exemples autorisés.
(() => {
  window.CIWorkshops ||= {}
  window.CIWorkshops.lecture = function (host, tool, emit, speak) {
    const d = tool.data
    const reveal = tool.reveal === true && typeof tool.answer === 'string' && tool.answer.length > 0
    const el = (tag, cls, text) => {
      const node = document.createElement(tag)
      node.className = cls
      if (text != null) node.textContent = text
      return node
    }
    const root = el('div', 'lt-work')
    host.append(root)
    const row = (extra = '') => {
      const node = el('div', 'lt-row ' + extra)
      root.append(node)
      return node
    }
    const display = () => {
      const node = row('lt-display')
      node.setAttribute('role', 'status')
      return node
    }
    function button(parent, label, handler, cls = '') {
      const node = el('button', 'lt-control ' + cls, label)
      node.type = 'button'
      node.addEventListener('click', () => handler(node))
      parent.append(node)
      return node
    }
    function listen(parent, text, caption = 'Réécouter', rate = 0.72, id = 'consigne') {
      return button(parent, caption, () => {
        emit('reecouter', id)
        speak(text, rate)
      }, 'lt-audio')
    }
    function select(node) {
      for (const other of node.parentElement.children) {
        if (other.tagName === 'BUTTON') other.setAttribute('aria-pressed', String(other === node))
      }
    }
    function card(text, extra = '') { return el('span', 'lt-card ' + extra, text) }
    function mark(unit) {
      const bar = unit === 'mot'
      const node = el('span', bar ? 'lt-stick' : 'lt-dot')
      node.setAttribute('aria-label', bar ? 'Un mot' : 'Une syllabe')
      return node
    }

    function album() {
      if (d.mode === 'couverture') {
        const area = row('lt-sky')
        const book = el('span', 'lt-book', d.icon)
        let angle = reveal ? 0 : 90
        book.style.transform = 'rotate(' + angle + 'deg)'
        area.append(book)
        button(area, '↻ Tourner', () => {
          angle += 90
          book.style.transform = 'rotate(' + angle + 'deg)'
          emit('orienter_livre', angle % 360)
        })
        return
      }
      if (d.mode === 'ligne') {
        const track = row('lt-track')
        const steps = Array.from({length: d.size}, () => card('', 'lt-step'))
        track.append(...steps)
        let index = 0
        steps[index].classList.add('lt-on')
        button(row(), 'Avancer →', () => {
          steps[index].classList.remove('lt-on')
          index = (index + 1) % steps.length
          steps[index].classList.add('lt-on')
          emit('suivre_sens_ligne', index + 1)
        })
        return
      }
      const tray = row()
      if (d.mode === 'portraits') {
        d.names.forEach((name, i) => {
          const btn = listen(tray, name, name, 0.76, name)
          btn.prepend(el('span', 'lr-face lr-face-' + i))
          btn.firstChild.append(el('span','lr-hair'),el('span','lr-eyes'),el('span','lr-smile'))
          btn.classList.add('lt-portrait')
        })
      } else {
        d.pictures.forEach(([name, emoji]) => {
          const btn = listen(tray, name, emoji, 0.76, name)
          btn.setAttribute('aria-label', 'Écouter le nom de cette image')
          btn.classList.add('lt-picture')
        })
      }
    }

    function timeline() {
      const parts = d.clips || d.sentences
      const tray = row()
      const focus = d.sentences && display()
      parts.forEach((part, i) => {
        const caption = d.clips ? '▶ ' + (i + 1) : 'Phrase ' + (i + 1)
        const key = button(tray, caption, btn => {
          select(btn)
          if (d.clips) {
            emit('reecouter_etape', i + 1)
            speak(part, 0.75)
          } else {
            emit('toucher_phrase_preuve', i + 1)
            focus.textContent = part
          }
        })
        key.setAttribute('aria-pressed', 'false')
        if (d.clips) key.setAttribute('aria-label', 'Réécouter le passage ' + (i + 1))
      })
      if (d.clips) listen(row(), d.question, 'La question', 0.8, 'question')
      else focus.textContent = '…'
    }

    function rhythm() {
      const area = display()
      const tray = row()
      const word = d.unit === 'mot'
      if (d.parts) {
        const witness = d.parts.join(word ? ' ' : '')
        const marks = d.parts.map(() => mark(d.unit))
        area.classList.add('lt-example')
        area.append(...marks)
        let index = 0
        listen(tray, witness, 'Écouter l’exemple', 0.74, 'exemple')
        button(tray, word ? 'Mot suivant' : 'Syllabe suivante', () => {
          marks.forEach((node, i) => node.classList.toggle('lt-active', i === index))
          speak(d.parts[index], 0.76)
          emit('suivre_exemple', index + 1)
          index = (index + 1) % d.parts.length
        })
        return
      }
      listen(tray, d.speech)
      let count = 0
      const hit = button(tray, word ? '+ Une barre' : '+ Un rond', () => {
        count++
        emit(word ? 'poser_barrette_mot' : 'poser_jeton_syllabe', count)
        update()
      })
      const back = button(tray, '⌫', () => {
        count--
        emit('retirer_marque', count)
        update()
      })
      back.setAttribute('aria-label', 'Retirer le dernier repère')
      function update() {
        area.replaceChildren(...Array.from({length: count}, () => mark(d.unit)))
        if (!count) area.textContent = '…'
        hit.disabled = count >= 5
        back.disabled = count === 0
      }
      update()
    }

    function line() {
      d.lines.forEach((words, lineIndex) => {
        const tray = row('lt-words')
        tray.append(el('span', 'lt-start', lineIndex ? '↳' : '→'))
        words.forEach((word, i) => {
          const key = button(tray, word === '___' ? '…' : word, btn => {
            root.querySelectorAll('.lt-words button').forEach(x => x.setAttribute('aria-pressed', String(x === btn)))
            emit('toucher_mot_preuve', (lineIndex + 1) + '.' + (i + 1))
          }, 'lt-word')
          key.setAttribute('aria-pressed', 'false')
        })
      })
    }

    function assembly() {
      const album = !!d.pictures
      const words = d.mode === 'phrase'
      const board = display()
      const tray = row()
      const parts = album ? d.pictures.map(pair => pair[1]) : d.parts
      const selected = []
      const keys = parts.map((part, i) => {
        const key = button(tray, part, () => {
          selected.push(i)
          emit(album ? 'placer_image' : words ? 'ordonner_etiquettes' : 'poser_lettre', album ? d.pictures[i][0] : part)
          update()
        }, album ? 'lt-picture' : 'lt-letter')
        if (album) key.setAttribute('aria-label', d.pictures[i][0])
        return key
      })
      const tools = row()
      listen(tools, d.speech)
      const back = button(tools, '⌫ Effacer', () => {
        selected.pop()
        emit('retirer_carte', selected.length)
        update()
      })
      function update() {
        keys.forEach((node, i) => { node.disabled = selected.includes(i) })
        back.disabled = !selected.length
        board.replaceChildren()
        if (words) board.textContent = selected.map(i => parts[i]).join(' ') || '…'
        else {
          board.append(el('span', 'lt-start', '→'))
          parts.forEach((_, i) => board.append(card(parts[selected[i]] || '·')))
        }
      }
      update()
    }

    function frame() {
      const [start, end] = d.frame.split('___')
      const area = display()
      const tray = row()
      function show(choice) {
        // Préserver l'élision de l'article français.
        area.replaceChildren(start, el('span', 'lt-insert', choice), choice.endsWith('’') ? end.trimStart() : end)
      }
      show('…')
      d.choices.forEach(text => {
        const key = button(tray, text, btn => {
          select(btn)
          emit('placer_etiquette', text)
          show(text)
        }, 'lt-letter')
        key.setAttribute('aria-pressed', 'false')
      })
    }

    function cards() {
      if (d.mode === 'loupe') {
        const letters = row()
        const tray = row()
        const zoom = el('span', 'lt-zoom', '…')
        zoom.setAttribute('role', 'status')
        tray.append(zoom)
        let current
        Array.from(d.word).forEach((letter, i) => {
          const key = button(letters, letter, btn => {
            select(btn)
            if (current) current.classList.remove('lt-mask')
            current = btn
            zoom.textContent = letter
            mask.disabled = false
            mask.setAttribute('aria-pressed', 'false')
            emit('observer_lettre', i + 1)
          }, 'lt-letter')
          key.setAttribute('aria-pressed', 'false')
        })
        const mask = button(tray, 'Cacher / revoir', btn => {
          const hidden = current.classList.toggle('lt-mask')
          zoom.textContent = hidden ? '…' : current.textContent
          btn.setAttribute('aria-pressed', String(hidden))
          emit('masquer_lettre', hidden ? 1 : 0)
        })
        mask.disabled = true
        return
      }
      const area = display()
      const tray = row()
      const model = d.model
      if (model) area.append(card(model), '↔')
      area.append(card('…'))
      d.choices.forEach(choice => {
        const key = button(tray, choice, btn => {
          select(btn)
          emit(model ? 'comparer_casse' : 'observer_carte', choice)
          area.replaceChildren()
          if (model) area.append(card(model), '↔')
          Array.from(choice).forEach(letter => area.append(card(letter)))
        }, 'lt-letter')
        key.setAttribute('aria-pressed', 'false')
      })
    }

    function fusion() {
      const area = display()
      const tray = row()
      let parts = d.parts
      let joined = false
      function show() {
        area.replaceChildren()
        if (!parts) area.textContent = '…'
        else if (joined) area.append(card(parts.join(''), 'lt-joined'))
        else parts.forEach(part => area.append(card(part, 'lt-arc')))
        fuse.disabled = !parts
        fuse.textContent = joined ? 'Séparer' : 'Réunir'
      }
      if (d.choices) d.choices.forEach(choice => {
        const key = button(tray, choice, btn => {
          select(btn)
          emit('choisir_syllabe', choice)
          parts = Array.from(choice)
          joined = false
          show()
        }, 'lt-letter')
        key.setAttribute('aria-pressed', 'false')
      })
      const fuse = button(tray, 'Réunir', () => {
        joined = !joined
        emit('fusionner', joined ? 1 : 0)
        show()
      })
      show()
    }

    function demonstration() {
      const result = tool.answer
      const board = display()
      board.classList.add('lt-demo')
      board.setAttribute('aria-label', 'Le modèle')
      if (d.unit && /^[1-5]$/.test(result)) {
        for (let n = 0; n < Number(result); n++) board.append(mark(d.unit))
        board.append(card(result))
      } else if (d.frame) {
        const [start, end] = d.frame.split('___')
        board.replaceChildren(start, el('span', 'lt-insert', result), result.endsWith('’') ? end.trimStart() : end)
      } else if (d.pictures) {
        const glyphs = new Map(d.pictures)
        result.split(' · ').forEach(text => board.append(card(glyphs.get(text) || text)))
      } else if (d.mode === 'dictee' || d.mode === 'phrase' || result.includes(' · ') || result.endsWith('.')) {
        const pieces = result.split(result.includes(' · ') ? ' · ' : result.includes(' ') ? ' ' : '')
        let cursor = 0
        board.append(...pieces.map(text => card(text)))
        button(row(), 'Suivre →', () => {
          Array.from(board.children).forEach((part, i) => part.classList.toggle('lt-on', i === cursor))
          emit('suivre_modele', cursor + 1)
          cursor = (cursor + 1) % pieces.length
        })
      } else if (d.mode === 'loupe' && d.word.includes(result)) {
        const start = d.word.indexOf(result)
        board.append(d.word.slice(0, start), el('span', 'lt-insert', result), d.word.slice(start + result.length))
      } else if (d.mode === 'casse') board.append(card(d.model), '↔', card(result))
      else if (d.names || d.choices || d.mode === 'cartes') {
        board.append(card(result))
        for (const key of root.querySelectorAll('.lt-control')) {
          if (key.textContent === result) key.classList.add('lt-model')
        }
      } else board.append(card(result))
    }

    switch (tool.name) {
      case 'ecoute_lente': {
        const tray = row()
        listen(tray, d.speech, 'Au ralenti', 0.62, 'lent')
        listen(tray, d.speech, 'À vitesse normale', 0.94, 'normal')
        break
      }
      case 'livre_images': album(); break
      case 'frise_recit': timeline(); break
      case 'bande_syllabes':
      case 'rythme_temoin': rhythm(); break
      case 'suivre_ligne': line(); break
      case 'cartes_lettres_sons': cards(); break
      case 'surligner_syllabes': fusion(); break
      case 'ordonner_images': assembly(); break
      case 'rail_fusion': d.mode === 'dictee' ? assembly() : fusion(); break
      case 'phrase_a_trous': d.mode === 'phrase' ? assembly() : frame(); break
    }
    if (reveal) demonstration()
  }
})()
