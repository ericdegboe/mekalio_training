positions = {
    "enseignant" => {
      title: "Enseignant du primaire",
      summary: "Évaluez les explications de l’IA et proposez des pistes pour guider les élèves.",
      region: "Afrique de l’Ouest", language: "Français", work_schedule: "Temps partiel"
    },
    "annotateur" => {
      title: "Annotateur de données",
      summary: "Classez et vérifiez les données utilisées pour entraîner nos modèles.",
      region: "Afrique de l’Ouest", language: "Français", work_schedule: "Temps partiel"
    }
  }
positions.each do |slug, attributes|
  JobPosition.find_or_create_by!(slug: slug) do |job|
    job.assign_attributes(attributes.merge(published_at: Time.current, requires_teaching_profile: slug == "enseignant"))
  end
end
