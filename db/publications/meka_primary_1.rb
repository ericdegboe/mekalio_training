Publication.find_or_create_by!(slug: Publication::MEKA_PRIMARY_1_SLUG) do |article|
  article.title = "MEKA Primary One"
  article.summary = "Notre premier modèle d’IA entraîné spécialement pour enseigner. Cette version est destinée à l’éducation primaire en Afrique de l’Ouest francophone. Nous l’entraînons à aider les enfants à comprendre des notions et à les réutiliser seuls dans de nouveaux exercices."
  article.category = PublicationCategory.find_or_create_by!(name: "Modèles")
  article.authors = [ PublicationAuthor.find_or_create_by!(name: "MeKalio") ]
  article.cover = "tablette"
  article.cover_alt = "Sur une tablette, un enfant compare deux images de la cour de l’école. Une flaque apparaît devant la porte sur la seconde."
  article.body = Rails.root.join("db/publications/meka_primary_1.md").read
  article.published_at = Time.current
end
