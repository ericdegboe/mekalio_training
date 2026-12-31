// Spoken public text only. Studio transcriptions and the on-screen
// sentence are separate and must never be rewritten to fix each other.
function surfaceMeasures(text) {
  const units = { ha: "hectare", a: "are", ca: "centiare" }
  return text
    .replace(/\b(\d+(?:,\d+)?)[ \u00a0\u202f]+(ha|a|ca)\b(?=$|[.,?!…;:)]|\s+(?:\d|[+−=]|et\b|au\b|à\b|de\b|pour\b))/gu,
      (_, number, unit) => number + " " + units[unit] + (Number(number.replace(",", ".")) >= 2 ? "s" : ""))
    .replace(/\b(mesure|superficie|surface|aire|lire) en (ha|a|ca)\b(?=$|[.,?!…])/giu,
      (_, name, unit) => name + " en " + units[unit.toLowerCase()] + "s")
}

export function pupilSpeech(text, { area = false } = {}) {
  if (area) text = surfaceMeasures(text)
  return text.replace(/(\d+)\s*\/\s*(\d+)/g, "$1 sur $2")
    .replaceAll("×", " fois ").replaceAll("÷", " divisé par ")
    .replaceAll("=", " égale ").replaceAll("+", " plus ").replaceAll("−", " moins ")
    .replace(/\s*·\s*/g, ", ").replaceAll("★", " étoile ").replaceAll("○", " rond ")
    .replaceAll("²", " au carré ").replaceAll("³", " au cube ")
    .replaceAll("<", " est inférieur à ").replaceAll(">", " est supérieur à ")
    .replace(/\s+/g, " ").trim()
}
