// Mekalio Lab UI interactions: theme toggle, SVG scenes mounting, blind review controls, shortcuts
function applyTheme(theme) {
  const next = theme === "light" ? "light" : "dark";
  document.documentElement.setAttribute("data-theme", next);
  try { localStorage.setItem("mekalio_theme", next); } catch (e) {}
  const label = next === "dark" ? "Passer au thème clair" : "Passer au thème sombre";
  document.querySelectorAll("[data-theme-toggle]").forEach((button) => {
    button.setAttribute("aria-label", label);
    button.title = label;
  });
}

function mountScenes() {
  if (!window.MekalioScenes) return;
  document.querySelectorAll("[data-scene-key]").forEach((el) => {
    const key = el.getAttribute("data-scene-key");
    if (!key) return;
    el.innerHTML = window.MekalioScenes.renderScene(key);
  });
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
  document.querySelectorAll("[data-filter-input]").forEach((input) => {
    if (boundFilterControls.has(input)) return;
    boundFilterControls.add(input);
    const selector = input.getAttribute("data-filter-target");
    input.addEventListener("input", () => {
      const q = input.value.trim().toLowerCase();
      document.querySelectorAll(selector).forEach((row) => {
        const hay = (row.getAttribute("data-search") || row.textContent || "").toLowerCase();
        row.style.display = !q || hay.includes(q) ? "" : "none";
      });
    });
  });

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

function initCopyButtons() {
  document.querySelectorAll("[data-copy-text]").forEach((btn) => {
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
  const saved = (function () { try { return localStorage.getItem("mekalio_theme"); } catch (e) { return null; } })();
  applyTheme(saved || document.documentElement.getAttribute("data-theme") || "dark");

  mountScenes();
  initReading();
  initReviewTimer();
  initBlindReviewForm();
  initClientFilters();
  initCopyButtons();
}

document.addEventListener("keydown", (e) => {
  if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === "k") {
    const search = document.querySelector("[data-global-search]");
    if (search) {
      e.preventDefault();
      search.focus();
      search.select();
    }
  }
});

document.addEventListener("click", (event) => {
  if (!event.target.closest("[data-theme-toggle]")) return;
  const current = document.documentElement.getAttribute("data-theme");
  applyTheme(current === "light" ? "dark" : "light");
});

document.addEventListener("DOMContentLoaded", initGlobalControls);
document.addEventListener("turbo:load", initGlobalControls);
