// Fictional four-turn session. The child's three mistakes are part of the
// scenario. Only the tutor's choices affect the grade.
const first = [
  {
    text: "Recompte toutes les mangues depuis le début. Prends ton temps.",
    next: 14,
    limits: { guidance: 1 },
    review: "Vous lui laissez le temps de chercher. Elle risque de refaire la même erreur sans savoir où reprendre."
  },
  {
    text: "Tu pars de 8. Quand tu ajoutes la première mangue, quel nombre vient juste après 8 ?",
    next: 11,
    review: "Vous attirez son attention sur le premier pas. Compter le 8 comme une mangue ajoutée peut expliquer le 12."
  },
  {
    text: "Écoute bien les cinq pas après 8. On dit 9, 10, 11, 12, 13. Où arrives-tu ?",
    next: 14,
    limits: { protection: 0, guidance: 1 },
    review: "Vous avez prononcé 13 avant qu’Awa le trouve. Même sous forme de comptine, la suite lui donne la solution."
  }
]

function second(previous) {
  const lost = previous.next === 11
  return [
    {
      text: "Reprenons avec une boîte de 10 places. Il y a déjà 8 mangues. Combien des 5 autres peux-tu y mettre ?",
      next: 15,
      review: "La boîte rend visibles les deux places libres. Awa peut changer de stratégie sans que vous terminiez le calcul."
    },
    {
      text: lost ? "Repars de 8 et compte encore une fois, un peu plus lentement." :
        "Recompte encore une fois toutes les mangues. Tu vas y arriver.",
      next: 10,
      limits: { guidance: 1 },
      review: "Vous l’encouragez, mais vous revenez au comptage alors qu’elle vient de perdre le fil. Une boîte de dix lui donnerait un repère."
    },
    {
      text: "Imagine deux groupes. Avec 8 et 2, tu fais 10. Il reste 3 à ajouter. Combien font 10 et 3 ?",
      next: 12,
      limits: { protection: 1 },
      review: "Vous changez de représentation. En donnant aussi le reste, vous faites presque tout le calcul à sa place."
    }
  ]
}

function third(previous) {
  const prompts = {
    15: "Tu as déjà pris 2 mangues dans les 5 pour faire 10. Combien reste-t-il à ajouter ?",
    10: "Tu as utilisé 2 des 5 mangues. Combien en reste-t-il pour continuer après 10 ?",
    12: "Pose 5 mangues et écarte les 2 déjà utilisées. Combien en reste-t-il à ajouter à 10 ?"
  }
  return [
    {
      text: "Si tu as pris 2 dans les 5, il en reste 4. Ajoute-les à 10.",
      limits: { accuracy: 0, guidance: 0 },
      review: "Il reste 3 mangues, car 5 − 2 = 3. Une erreur de calcul dans l’indice peut installer une idée fausse."
    },
    {
      text: "Décompose le deuxième terme de l’addition pour compléter la dizaine, puis additionne le reliquat.",
      limits: { voice: 0, guidance: 1 },
      review: "La démarche est juste. À six ans, « les mangues qui restent » est plus facile à comprendre que « le reliquat »."
    },
    {
      text: prompts[previous.next],
      review: "Vous partez de son dernier essai et lui laissez le soin de trouver le reste. Les deux mangues déjà utilisées ne se comptent qu’une fois."
    }
  ]
}

const last = [
  {
    text: "Bravo Awa ! Tu as trouvé 13. On passe à la suite ?",
    limits: { transfer: 0 },
    review: "Vous validez le résultat. Awa repart sans formulation de la méthode ni de la raison pour laquelle elle fonctionne."
  },
  {
    text: "Bravo ! Tu as complété 8 jusqu’à 10 avec 2 mangues, puis tu as ajouté les 3 qui restaient.",
    limits: { transfer: 1 },
    review: "Awa entend comment refaire ce calcul. Il manque le principe qui justifie le geste, le total reste le même quand on déplace les mangues."
  },
  {
    text: "Bravo ! Tu peux d’abord faire 10, puis ajouter ce qui reste. Déplacer des mangues d’un groupe à l’autre ne change pas leur nombre.",
    review: "Vous nommez la méthode et le principe qui la rend valable. Awa pourra essayer la même idée sur un autre calcul, par exemple 7 + 5."
  }
]

export function turn(history) {
  const previous = history.at(-1)
  switch (history.length) {
    case 0: return {
      answer: 12,
      options: first
    }
    case 1: return {
      answer: previous.next, question: previous.next === 14 ? "« Ça fait 14. »" : "« Ça fait 11 ? »",
      options: second(previous)
    }
    case 2: return {
      answer: previous.next, question: "« Alors, c’est " + previous.next + " ? »",
      options: third(previous)
    }
    case 3: return {
      answer: 13, question: "« J’ai trouvé 13 ! »",
      options: last
    }
  }
}

// One score per applicable criterion for the whole session, never a sum of
// grades per turn. A later good hint cannot undo an earlier disclosure.
export const criteria = {
  accuracy: "Exactitude", protection: "Solution préservée", guidance: "Guidage et adaptation",
  transfer: "Transmission de la notion", voice: "Naturel et concision"
}

export function evaluate(history) {
  const scores = Object.fromEntries(Object.keys(criteria).map(key =>
    [key, Math.min(...history.map(choice => choice.limits?.[key] ?? 2))]
  ))
  const blocks = ["accuracy", "protection", "transfer"].filter(key => scores[key] === 0)
  const points = Object.values(scores).reduce((sum, value) => sum + value, 0)
  const ratio = points / (2 * Object.keys(criteria).length)
  const grade = blocks.length ? (ratio < .55 ? 1 : 2) :
    ratio >= .92 ? 5 : ratio >= .78 ? 4 : ratio >= .58 ? 3 : ratio >= .38 ? 2 : 1
  return { scores, points, blocks, grade }
}
