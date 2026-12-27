# Read-only verification of the newly imported CI baseline.
raise "Base interdite" unless Rails.env.local? && ApplicationRecord.connection.current_database == "meka_v2_#{Rails.env}"
ApplicationRecord.transaction do
  ApplicationRecord.connection.execute("SET TRANSACTION READ ONLY")
  puts MekaV2::CiCatalogue.verify!.to_json
  puts({ classes: GradeLevel.pluck(:code), lessons: Lesson.group(:version_number, :status).count,
    exercises: Exercise.group(:version_number, :status, :training_allowed, :publication_allowed).count,
    by_engine: Exercise.group(:template_engine).count, errors: ErrorFamily.count, words: LexicalEntry.count,
    groups: LineageGroup.count, trees: CurriculumTree.count }.to_json)
  index = MekaV2::ReviewSources.index
  pages = CurriculumUnit.includes(:lessons).flat_map do |unit|
    index.pages(unit, lessons: unit.lessons).map { |ref| ref.values_at(:sha, :page) }
  end.uniq
  pages.each do |sha, page|
    raise "Aperçu indisponible · #{sha}/#{page}" unless MekaV2::SourcePreview.render(sha, page)
  end
  puts "PDF · #{pages.size} pages vérifiées"
end
