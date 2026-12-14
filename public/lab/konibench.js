const benchFilter = document.querySelector("#bench-filter")
const benchRates = new Intl.NumberFormat("fr-FR", {
  minimumFractionDigits: 1, maximumFractionDigits: 1, roundingMode: "halfEven"
})

function showBenchResults() {
  const { value, dataset: { total } } = benchFilter.selectedOptions[0]
  document.querySelector("#bench-pair-note").hidden = value !== "Paires contrastées"
  document.querySelectorAll(".bench-chart [data-scores]").forEach(row => {
    const count = JSON.parse(row.dataset.scores)[value]
    const rate = 100 * count / total
    row.querySelector(".bench-count").textContent = count + " / " + total
    row.querySelector(".bench-bar span").style.width = rate + "%"
    row.querySelector(".bench-rate").textContent = benchRates.format(rate) + " %"
  })
}

benchFilter.closest("label").hidden = false
benchFilter.addEventListener("change", showBenchResults)
window.addEventListener("pageshow", showBenchResults)
