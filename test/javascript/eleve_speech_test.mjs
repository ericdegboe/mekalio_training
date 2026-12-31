import test from "node:test"
import assert from "node:assert/strict"
import { pupilSpeech } from "../../app/javascript/meka_renderers/pupil_speech.js"

test("the child's reader never turns a verb into an area", () => {
  const sentences = [
    "Un écart de 9 a échappé aux deux premiers contrôles.",
    "La valeur de rang 3 a autant de mesures de chaque côté.",
    "Nana a 7 livres et Ali en a 4. Qui en a le plus et de combien ?",
    "Il y en a 15, avec 2 cubes dans chacune."
  ]
  for (const text of sentences) {
    assert.equal(pupilSpeech(text), text)
    assert.equal(pupilSpeech(text, { area: true }), text)
  }
})

test("only an area lesson expands the area symbols, with singulars and plurals", () => {
  const text = "La mesure en a. La parcelle couvre 1 ha 8 a 3 ca."
  assert.equal(pupilSpeech(text), text)
  assert.equal(pupilSpeech(text, { area: true }), "La mesure en ares. La parcelle couvre 1 hectare 8 ares 3 centiares.")
  assert.equal(pupilSpeech("Le plan a 1 a et 5 ca.", { area: true }), "Le plan a 1 are et 5 centiares.")
  assert.equal(pupilSpeech("Il reste 8 ares."), "Il reste 8 ares.")
  assert.equal(pupilSpeech("1/2 × 4 = 2."), "1 sur 2 fois 4 égale 2.")
})
