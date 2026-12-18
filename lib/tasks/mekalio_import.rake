namespace :mekalio do
  desc "Importe toutes les données réelles depuis meka_01 (idempotent, lecture seule sur meka_01)"
  task import_all: :environment do
    source = ENV.fetch("MEKA01_ROOT", Meka01Importer::DEFAULT_SOURCE_ROOT)
    puts "Import Mekalio depuis #{source}..."
    counts = Meka01Importer.new(source_root: source).run!
    counts.each { |k, v| puts "  - #{k}: #{v}" }
    puts "Import terminé avec succès !"
  end
end

namespace :mekalio do
  desc "Écrit le lot JSON d'une notion sur la sortie standard (NOTION=M01, GRADE=CI, SUBJECT=maths)"
  task export_bundle: :environment do
    scope = { "notion_code" => ENV.fetch("NOTION", "M01"), "grade_code" => ENV.fetch("GRADE", "CI"),
              "subject_code" => ENV.fetch("SUBJECT", "maths") }
    scope["chapter_code"] = ENV["CHAPTER"] if ENV["CHAPTER"].present?
    bundle = SyncBundleExporter.new(SyncBundle.notion!(scope)).as_json
    puts JSON.generate(bundle)
  end

  desc "Actualise les preuves M01 depuis les archives locales, en conservant les décisions et les missions"
  task refresh_evidence: :environment do
    root = ENV.fetch("MEKA01_ROOT", Meka01Importer::DEFAULT_SOURCE_ROOT)
    Meka01Importer.new(source_root: root).refresh_evidence!.each { |key, count| puts "#{key}: #{count}" }
  end

  desc "Importe les 378 cartes Maths V2 (EXP-12) et relie les scènes spatiales paramétriques de M01"
  task import_exp12_scenes: :environment do
    path = ENV.fetch("EXP12_SCENES", Exp12ScenesImporter::DEFAULT_SCENES_PATH)
    counts = Exp12ScenesImporter.new(scenes_path: path).run!
    puts "Import scènes paramétriques terminé : #{counts.inspect}"
  end

  desc "Importe toute la lignée MEKA Primary 1.0 → 2.3-final, KoniBench Étage 2 v1.1 et les coûts exacts (idempotent)"
  task import_exp17: :environment do
    counts = Exp17MekaPrimaryImporter.new.run!
    puts "Import MEKA Primary 1.0 → 2.3-final terminé :"
    counts.each { |k, v| puts "  - #{k}: #{v}" }
  end
end
