# Les relectures et les décisions de publication dans MeKa Admin restent prioritaires.
Publication.find_or_create_by!(slug: Publication::KONIBENCH_SLUG) do |article|
  article.title = "Comment KoniBench évalue la capacité d’une IA à enseigner"
  article.summary = "Awa vient de trouver que 8 + 5 font 13. Que doit encore lui expliquer son tuteur ? De la première erreur à la note sur cinq, suivons une séance de KoniBench."
  article.category = PublicationCategory.find_or_create_by!(name: "Évaluation")
  article.authors = [ PublicationAuthor.find_or_create_by!(name: "MeKalio") ]
  article.cover = "enseignant-tablette"
  article.cover_alt = "Un enseignant et un élève regardent ensemble une tablette en classe."
  article.body = Rails.root.join("db/publications/konibench.md").read
  article.sources = <<~MD
    - [KoniBench Primary v1.1 — Résultats de l’épreuve hybride (JSON)](/lab/konibench-primary-v1-1.json)
    - [KoniBench Primary v1.0 — Résultats de l’épreuve autonome (JSON)](/lab/konibench-primary-v1.json)
    - [MRBench — Évaluer les réponses des tuteurs en mathématiques](https://aclanthology.org/2025.naacl-long.57/)
    - [TutorBench — Évaluer le tutorat à partir de critères propres à chaque exercice](https://arxiv.org/abs/2510.02663)
    - [DrawEduMath — Comprendre le raisonnement à partir des copies d’élèves](https://drawedumath.org/)
  MD
  article.published_at = Time.current
end
