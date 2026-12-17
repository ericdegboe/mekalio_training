// Only public instructions are used for the previews. A gallery thumbnail
// stays on the first screen and must never contain a nested button.
function mountPrimarySequence(el, spec) {
  const masked = spec.mask_after_reading === true;
  const first = spec.state;
  const next = masked ? { ...first, texte: "Texte caché", question: spec.recall_question || first.question } : spec.next_state;
  const screen = document.createElement("div");
  const button = document.createElement("button");
  button.type = "button";
  button.className = "btn btn-sm";
  screen.setAttribute("aria-live", "polite");
  let advanced = false, viewed = false;
  const draw = () => {
    const initial = masked && viewed ? { ...first, question: next.question } : first;
    screen.innerHTML = window.MekalioToolsSvg.renderTool(spec.tool_id, advanced ? next : initial);
    button.textContent = masked
      ? (advanced ? "Revoir le texte" : "Masquer le texte")
      : (advanced ? "Revoir la première étape" : "Après la réponse, montrer la suite");
  };
  button.onclick = () => { viewed = true; advanced = !advanced; draw(); };
  draw();
  el.replaceChildren(screen, button);
}

// Mekalio Lab UI interactions: SVG scenes, blind review controls, shortcuts
function mountScenes(root = document) {
  if (window.MekalioScenes) {
    root.querySelectorAll("[data-scene-key]").forEach((el) => {
      const key = el.getAttribute("data-scene-key");
      if (!key) return;
      el.innerHTML = window.MekalioScenes.renderScene(key, { imageOnly: el.hasAttribute("data-scene-image-only") });
      if (el.dataset.sceneLabel) {
        el.querySelector("svg")?.setAttribute("aria-label", el.dataset.sceneLabel);
      }
    });
  }
  if (window.MekalioToolsSvg) {
    root.querySelectorAll("[data-tool-scene]").forEach((el) => {
      const raw = el.getAttribute("data-tool-scene");
      if (!raw) return;
      try {
        const spec = JSON.parse(raw);
        if (spec.tool_id === "support_primaire" && (spec.next_state || spec.mask_after_reading) &&
            el.getAttribute("aria-hidden") !== "true" && !el.closest("a")) {
          mountPrimarySequence(el, spec);
          return;
        }
        el.innerHTML = window.MekalioToolsSvg.renderTool(spec.tool_id, spec.state || {});
        if (el.dataset.sceneLabel && spec.tool_id !== "support_primaire") {
          el.querySelector("svg")?.setAttribute("aria-label", el.dataset.sceneLabel);
        }
      } catch (_err) {
        // Ignore malformed inline JSON specs safely
      }
    });
  }
}

// Turbo restores cloned elements on Back. Bind listeners to each actual node.
const timedForms = new WeakSet();
const boundBlindForms = new WeakSet();
const boundFilterControls = new WeakSet();

function initReviewTimer() {
  const form = document.querySelector("input[name=review_token]")?.form;
  if (!form || timedForms.has(form)) return;
  timedForms.add(form);
  const timerEl = document.querySelector("[data-review-timer]");
  const durationInput = form.querySelector("input[name='duration_seconds']");
  const startTs = Date.now();

  if (timerEl) {
    const updateTimer = () => {
      const secs = Math.floor((Date.now() - startTs) / 1000);
      const m = String(Math.floor(secs / 60)).padStart(2, "0");
      const s = String(secs % 60).padStart(2, "0");
      timerEl.textContent = `${m}:${s}`;
      if (durationInput) durationInput.value = String(secs);
    };
    updateTimer();
    const tid = setInterval(() => {
      if (!document.body.contains(form)) { clearInterval(tid); return; }
      updateTimer();
    }, 1000);
  }

}

function initBlindReviewForm() {
  const form = document.querySelector("[data-blind-review-form]");
  if (!form || boundBlindForms.has(form)) return;
  boundBlindForms.add(form);

  const submitBtn = form.querySelector("[data-blind-submit]");
  const statusEl = form.querySelector("[data-blind-status]");
  function updateState() {
    const requiredInputs = form.querySelectorAll("input[data-required-score]");
    let missing = 0;
    requiredInputs.forEach((inp) => { if (!inp.value) missing += 1; });
    const prefVal = form.querySelector("input[name='preference']")?.value;
    if (!prefVal) missing += 1;

    // Highlight preferred response card border
    const cardA = document.querySelector("[data-response-card='A']");
    const cardB = document.querySelector("[data-response-card='B']");
    if (cardA && cardB) {
      cardA.classList.toggle("is-preferred-a", prefVal === "A" || prefVal === "much_A");
      cardB.classList.toggle("is-preferred-b", prefVal === "B" || prefVal === "much_B");
    }

    if (submitBtn) submitBtn.disabled = missing > 0;
    if (statusEl) {
      if (missing === 0) {
        statusEl.textContent = "Prêt à enregistrer";
        statusEl.classList.remove("text-amber");
        statusEl.classList.add("text-green");
      } else {
        statusEl.textContent = `${missing} critère${missing > 1 ? "s" : ""} restant${missing > 1 ? "s" : ""}`;
        statusEl.classList.remove("text-green");
        statusEl.classList.add("text-amber");
      }
    }
  }

  form.querySelectorAll("[data-score-btn]").forEach((btn) => {
    btn.addEventListener("click", () => {
      const targetName = btn.getAttribute("data-target");
      const val = btn.getAttribute("data-value");
      const side = btn.getAttribute("data-side");
      const hidden = form.querySelector(`input[name='${targetName}']`);
      if (hidden) hidden.value = val;
      form.querySelectorAll(`[data-score-btn][data-target='${targetName}']`).forEach((sib) => {
        const active = sib === btn;
        sib.setAttribute("aria-pressed", active ? "true" : "false");
        sib.classList.toggle(`is-active-${side}`, active);
      });
      updateState();
    });
  });

  form.querySelectorAll("[data-pref-btn]").forEach((btn) => {
    btn.addEventListener("click", () => {
      const val = btn.getAttribute("data-value");
      const hidden = form.querySelector("input[name='preference']");
      if (hidden) hidden.value = val;
      form.querySelectorAll("[data-pref-btn]").forEach((sib) => {
        const active = sib === btn;
        sib.setAttribute("aria-checked", active ? "true" : "false");
        sib.classList.toggle("is-selected", active);
      });
      updateState();
    });
  });

  document.querySelectorAll("[data-flag-btn]").forEach((btn) => {
    btn.addEventListener("click", () => {
      const side = btn.getAttribute("data-side");
      const code = btn.getAttribute("data-flag-code");
      const cb = form.querySelector(`input[name='flags_${side}[]'][value='${code}']`);
      if (!cb) return;
      cb.checked = !cb.checked;
      btn.setAttribute("aria-pressed", cb.checked ? "true" : "false");
      btn.classList.toggle("is-flagged", cb.checked);
    });
  });

  document.addEventListener("keydown", (e) => {
    if (!document.body.contains(form) || e.target.closest("dialog[open]")) return;
    if ((e.metaKey || e.ctrlKey) && e.key === "Enter") {
      if (submitBtn && !submitBtn.disabled) {
        e.preventDefault();
        form.requestSubmit();
      }
    }
  });

  updateState();
}

function initClientFilters() {
  // Tab filters (e.g., mission queue tabs)
  document.querySelectorAll("[data-tab-group]").forEach((group) => {
    if (boundFilterControls.has(group)) return;
    boundFilterControls.add(group);
    const targetSel = group.getAttribute("data-tab-target");
    group.querySelectorAll("[data-tab-value]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const val = btn.getAttribute("data-tab-value");
        group.querySelectorAll("[data-tab-value]").forEach((b) => {
          const on = b === btn;
          b.setAttribute("aria-selected", on ? "true" : "false");
          b.classList.toggle("is-active", on);
        });
        document.querySelectorAll(targetSel).forEach((item) => {
          const kind = item.getAttribute("data-tab-kind");
          item.style.display = val === "all" || kind === val ? "" : "none";
        });
      });
    });
  });
}

function initCopyButtons(root = document) {
  root.querySelectorAll("[data-copy-text]").forEach((btn) => {
    if (btn.dataset.bound === "true") return;
    btn.dataset.bound = "true";
    btn.addEventListener("click", async () => {
      const txt = btn.getAttribute("data-copy-text");
      try {
        await navigator.clipboard.writeText(txt);
        const orig = btn.textContent;
        btn.textContent = "Copié ✓";
        setTimeout(() => { btn.textContent = orig; }, 1600);
      } catch (e) {}
    });
  });
}

function initReading() {
  const synth = window.speechSynthesis;
  if (!synth || !window.SpeechSynthesisUtterance) return;

  function updateVoices() {
    const french = synth.getVoices().find((voice) => voice.localService && /^fr([-_]|$)/i.test(voice.lang));
    document.querySelectorAll("[data-read-aloud]").forEach((button) => {
      button.hidden = !french;
      button.nextElementSibling.hidden = Boolean(french);
      button.onclick = french && (() => {
        synth.cancel();
        const utterance = new SpeechSynthesisUtterance(button.dataset.readAloud);
        utterance.voice = french;
        utterance.lang = french.lang;
        synth.speak(utterance);
      });
    });
  }
  updateVoices();
  synth.onvoiceschanged = updateVoices;
}

document.addEventListener("turbo:before-visit", () => window.speechSynthesis?.cancel());

function initGlobalControls() {
  mountScenes();
  initReading();
  initReviewTimer();
  initBlindReviewForm();
  initClientFilters();
  initCopyButtons();
}

document.addEventListener("DOMContentLoaded", initGlobalControls);
document.addEventListener("turbo:load", initGlobalControls);
document.addEventListener("turbo:frame-load", (event) => {
  const frame = event.target;
  if (frame.matches("#curriculum_unit, [data-exercise-detail]")) {
    mountScenes(frame);
    initCopyButtons(frame);
  }
});
