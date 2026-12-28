namespace :konibench do
  desc "Importer une campagne KoniBench v3.2 (DIR, CODE, NAME, SCOPE, LAUNCHED_BY_EMAIL facultatif)"
  task :import_run, %i[dir code name scope launched_by_email] => :environment do |_, args|
    input = %i[dir code name scope launched_by_email].index_with do |key|
      args[key] || ENV[key.to_s.upcase] || ENV[key.to_s]
    end
    abort "Paramètres requis · DIR, CODE, NAME, SCOPE" if input.except(:launched_by_email).values.any?(&:blank?)
    run = Konibench::RunImporter.new(**input).run!
    puts "#{run.code} · #{run.banks.count} banques · #{run.executions.count} exécutions · #{run.status}"
  end

  desc "Vérifier et importer les huit banques scellées de KoniBench V2"
  task import_banks: :environment do
    banks = Konibench::BankImporter.new.run!
    scenarios = Konibench::Scenario.where(bank: banks)
    criteria = Konibench::Criterion.where(scenario_id: scenarios.select(:id))
    puts "#{banks.size} banques · #{scenarios.count} fiches · #{criteria.count} critères · " \
      "#{Konibench::Trap.count} pièges · #{Konibench::Model.count} modèles"
  end
end
