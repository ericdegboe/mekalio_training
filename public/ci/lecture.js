// La lecture autonome reste silencieuse. Seules les consignes, les images
// et les dictées disposent d'une piste orale.
(() => {
  const node = (tag, cls, text) => {
    const el = document.createElement(tag);
    el.className = cls;
    if (text != null) el.textContent = text;
    return el;
  };

  const action = (cls, label, handle) => {
    const el = node("button", cls);
    el.type = "button";
    el.setAttribute("aria-label", label);
    el.addEventListener("click", handle);
    return el;
  };

  function speaker() {
    const ns = "http://www.w3.org/2000/svg";
    const svg = document.createElementNS(ns, "svg");
    svg.setAttribute("viewBox", "0 0 24 24");
    svg.setAttribute("aria-hidden", "true");
    const path = document.createElementNS(ns, "path");
    path.setAttribute("d", "M3 9h4l5-4v14l-5-4H3Z M16 8a5 5 0 0 1 0 8 M19 5a9 9 0 0 1 0 14");
    path.setAttribute("fill", "none");
    path.setAttribute("stroke", "currentColor");
    path.setAttribute("stroke-width", "2");
    path.setAttribute("stroke-linejoin", "round");
    path.setAttribute("stroke-linecap", "round");
    svg.append(path);
    return svg;
  }

  function cover(icon, side) {
    const book = node("span", "lr-cover");
    book.setAttribute("aria-hidden", "true");
    book.style.transform = "rotate(" + ({ "à l’endroit": 0, "couché": 90, "à l’envers": 180 })[side] + "deg)";
    book.append(node("span", "lr-subject", icon));
    return book;
  }

  function portrait(index) {
    const face = node("span", "lr-face lr-face-" + index);
    face.setAttribute("aria-hidden", "true");
    face.append(node("span", "lr-hair"), node("span", "lr-eyes"), node("span", "lr-smile"));
    return face;
  }

  window.CIExtras ||= {};
  window.CIExtras.lecture = (container, item, choose, speak) => {
    const { scene, options, audio } = item;
    const names = [...options].sort();
    const pictures = new Map(scene.pictures);
    const root = node("div", "lr-game");
    container.append(root);

    const gestures = [];
    const log = (action, value) => {
      if (gestures.length < 48) gestures.push({ action, value });
    };
    const listen = (value, label) => {
      const btn = action("lr-voice", label, () => {
        log("listen", value === audio ? "consigne" : value);
        speak(value);
      });
      btn.append(speaker());
      return btn;
    };
    const submit = value => {
      log("submit", value);
      choose(value, { gestes: gestures.slice() });
    };

    if (audio) {
      const sound = listen(audio, "Écouter la consigne");
      sound.classList.add("lr-narrator");
      sound.append(node("span", "lr-sound-label", "Écouter"));
      root.append(sound);
    }
    if (scene.text) {
      const reading = node("div", "lr-reading" + (scene.text.length < 9 ? " lr-large" : ""));
      const [before, after] = scene.text.split("___");
      reading.append(before);
      if (after !== undefined) reading.append(node("span", "lr-blank", "…"), after);
      root.append(reading);
    }

    const row = (count, extra = "") => {
      const cards = node("div", "lr-row " + extra);
      cards.style.setProperty("--lr-columns", Math.min(4, count));
      return cards;
    };
    const external = (wrapper, name) => {
      if (scene.people || pictures.size) {
        const player = listen(name, "Écouter le nom de cette image");
        wrapper.append(player);
      }
    };

    // Les contrôles d'assemblage sont réversibles. Les valeurs proposées
    // côté serveur contiennent toutes les permutations, y compris les erreurs.
    if (scene.counter || scene.order !== undefined) {
      const counting = Boolean(scene.counter);
      const tiles = counting ? [] : options[0].split(scene.order);
      const size = counting ? options.length : tiles.length;
      const slots = row(size, "lr-slots" + (scene.order === " " ? " lr-words" : ""));
      slots.style.setProperty("--lr-columns", size);
      slots.setAttribute("role", "status");
      const bank = row(counting ? 1 : tiles.length, counting ? "lr-counter" : scene.order === " " ? "lr-words" : "");
      const selected = [];
      const touches = [];
      const controls = node("div", "lr-controls");
      const undo = action("lr-key lr-back", "Effacer le dernier geste", () => {
        const index = selected.pop();
        log("undo", counting ? 1 : tiles[index]);
        update();
      });
      undo.textContent = "⌫";
      const ok = action("ci-btn lr-confirm", "Valider", () => {
        submit(counting ? String(selected.length) : selected.map(i => tiles[i]).join(scene.order));
      });
      ok.textContent = "✓ Valider";
      controls.append(undo, ok);

      function update() {
        slots.replaceChildren();
        for (let i = 0; i < size; i++) {
          const token = tiles[selected[i]];
          const slot = node("span", "lr-slot");
          if (i < selected.length) {
            slot.classList.add("lr-filled");
            if (counting) slot.append(node("span", "lr-dot"));
            else slot.textContent = pictures.get(token) || token;
          } else if (pictures.size) slot.textContent = String(i + 1);
          slots.append(slot);
        }
        touches.forEach((btn, i) => {
          btn.disabled = counting ? selected.length >= size : selected.includes(i);
        });
        undo.disabled = !selected.length;
        ok.disabled = counting ? selected.length === 0 : selected.length !== size;
        if (counting) slots.setAttribute("aria-label", selected.length + " jetons");
      }

      (counting ? ["Un jeton"] : tiles).forEach((token, index) => {
        const wrapper = node("div", "lr-unit");
        const key = action("lr-key", counting ? "Poser un jeton" : token, () => {
          selected.push(index);
          log("place", token);
          update();
        });
        if (counting) key.append(node("span", "lr-dot"), " +");
        else key.textContent = pictures.get(token) || token;
        wrapper.append(key);
        external(wrapper, token);
        bank.append(wrapper);
        touches.push(key);
      });

      root.append(slots, bank, controls);
      update();
      return;
    }

    const cards = row(options.length, scene.line ? "lr-line" : "");
    (scene.line || options).forEach(value => {
      const wrapper = node("div", "lr-unit");
      const btn = action("lr-key", value, () => submit(value));
      if (scene.book) btn.append(cover(scene.book, value));
      else if (scene.people) btn.append(portrait(names.indexOf(value)), node("span", "lr-name", value));
      else if (pictures.has(value)) {
        const picture = pictures.get(value);
        const repeated = Array.from(picture).length > 1 && Array.from(picture).every(p => p === Array.from(picture)[0]);
        btn.append(node("span", repeated ? "lr-group" : "lr-image", picture));
      } else {
        btn.textContent = value;
        if (value.length > 3) btn.classList.add("lr-small");
      }
      wrapper.append(btn);
      external(wrapper, value);
      cards.append(wrapper);
    });
    root.append(cards);
  };
})();
