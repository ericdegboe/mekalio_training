namespace :meka_v2 do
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
