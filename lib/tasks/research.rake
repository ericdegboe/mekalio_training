namespace :research do
  desc "Importer une archive locale vérifiée (DIR=...)"
  task import: :environment do
    Research::Importer.new(ENV.fetch("DIR")).run!
    Rake::Task["research:verify"].invoke
  end

  desc "Vérifier les empreintes, les liens et la couverture du registre"
  task verify: :environment do
    archive = Research::Verifier.check!
    puts "#{archive.hashes.size} fichiers vérifiés · #{ResearchHypothesis.count} hypothèses · #{ResearchRun.count} exécutions"
    puts "#{SftConversation.count} conversations · #{SftDataset.count} dataset#{'s' if SftDataset.count > 1} · #{SftDatasetItem.count} exemples"
    puts "SHA256SUMS · #{Digest::SHA256.file(archive.root.join('SHA256SUMS')).hexdigest}"
  end

  desc "Copier le registre vérifié dans un nouveau dossier privé (DIR=...)"
  task export: :environment do
    package = Research::Verifier.check!.export!(ENV.fetch("DIR"))
    puts "#{package.hashes.size} fichiers vérifiés dans #{package.root}"
  end

  desc "Figer un dataset déjà importé après contrôle de sa couverture (DATASET=...)"
  task freeze: :environment do
    dataset = Research::Registry.freeze_dataset!(ENV.fetch("DATASET"))
    puts "#{dataset.code} · #{dataset.status}"
  end

  desc "Inscrire un essai et figer le protocole sans exécuter de calcul"
  task start: :environment do
    run = Research::Registry.start!(hypothesis_code: ENV.fetch("HYPOTHESIS"), code: ENV.fetch("CODE"),
      title: ENV.fetch("TITLE"), kind: ENV.fetch("KIND"), dataset_code: ENV["DATASET"], source_model_run_code: ENV["SOURCE"])
    puts "Inscription seule · #{run.manifest_path}"
  end
end
