namespace :mekalio do
  desc "Importer les cours, fiches, bilans et dépendances du primaire après le CI"
  task import_primary: :environment do
    receipt = PrimaryCurriculumImporter.new.run!
    puts receipt.receipt_json.to_json
  end
end
