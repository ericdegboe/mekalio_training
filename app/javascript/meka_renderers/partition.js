// Rails offers only legal changes to the two neighbouring piles. Preview
// the change locally, then submit the matching signed position on release.
function previewLots(range) {
  const board = range.closest("[data-partition]")
  const left = Number(range.dataset.pair)
  const maximum = Number(range.max)
  const setAmount = (i, value) => {
    board.querySelector(`[data-amount="${i}"]`).textContent = value
    board.querySelector(`.partition-total [data-lot="${i}"]`).style.flexGrow = value
  }
  return () => {
    const n = range.valueAsNumber
    setAmount(left, n)
    setAmount(left + 1, maximum - n)
    range.setAttribute("aria-valuetext", `${n} et ${maximum - n}`)
    range.style.setProperty("--split", `${100 * n / maximum}%`)
  }
}

function previewSample(range) {
  const track = range.closest("[data-sample]")
  return () => {
    const amount = range.valueAsNumber
    track.style.setProperty("--offset", (100 * amount / Number(range.dataset.scale)) + "%")
    range.setAttribute("aria-valuetext", "Repère " + amount)
  }
}

function mountRange(range, preview) {
  const form = range.form
  const choices = form.querySelector("select")
  choices.hidden = true
  form.querySelector("button").hidden = true
  range.hidden = false
  preview()
  range.addEventListener("input", () => {
    document.dispatchEvent(new Event("notebook:work"))
    preview()
  })
  range.addEventListener("change", () => {
    const next = choices.querySelector(`[data-quantity="${range.value}"]`)
    if (!next) return
    choices.value = next.value
    form.requestSubmit()
  })
}

export function mountPartitions() {
  document.querySelectorAll("[data-partition] input[data-pair][hidden]").forEach(el => mountRange(el, previewLots(el)))
  document.querySelectorAll("input[data-sample-position][hidden]").forEach(el => mountRange(el, previewSample(el)))
}
