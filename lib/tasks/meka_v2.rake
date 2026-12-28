namespace :meka_v2 do
  desc "Simuler la consolidation des preuves du catalogue, sans écriture"
  task reviews: :environment do
    puts JSON.pretty_generate(MekaV2::ReviewConsolidation.new.preview)
  end

  desc "Enregistrer les relectures du plan confirmé (ADMIN_ID et REVIEW_SHA256 requis)"
  task apply_reviews: :environment do
    sha = ENV.fetch("REVIEW_SHA256")
    actor = User.find(ENV.fetch("ADMIN_ID"))
    puts JSON.pretty_generate(MekaV2::ReviewConsolidation.new.apply!(actor: actor, expected_sha256: sha))
  end

  desc "Décision individuelle (ADMIN_ID, EXERCISE, REVISION, STATUS et REASON requis)"
  task review_decision: :environment do
    exercise = Exercise.find_by!(code: ENV.fetch("EXERCISE"))
    MekaV2::CatalogueReview.decide!(exercise, actor: User.find(ENV.fetch("ADMIN_ID")),
      status: ENV.fetch("STATUS"), revision: ENV.fetch("REVISION"), reason: ENV.fetch("REASON"))
    puts "#{exercise.code} · #{exercise.status} · #{exercise.revision}"
  end

  desc "Import local des lots scellés (SUBJECT, GRADE, LOT)"
  task import: :environment do
    MekaV2::Importer.new(subject: ENV["SUBJECT"], grade: ENV["GRADE"], lot: ENV["LOT"]).run!
    puts "Import terminé · #{CurriculumUnit.count} unités · #{Lesson.count} cours · #{Exercise.count} exercices"
  end

  desc "Remplacer le catalogue primaire scellé dans la base locale et vérifier son intégrité"
  task replace_primary: :environment do
    raise "Réservé à la base de développement locale" unless Rails.env.development?
    puts JSON.pretty_generate(MekaV2::CiCatalogue.replace!(grade: nil))
  end
end
