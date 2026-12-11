namespace :mekalio do
  desc "Importe les 46 unités de mathématiques, lecture et pensée critique du CI en relecture"
  task import_ci_curriculum: :environment do
    batch = CiCurriculumImporter.new(source_root: ENV.fetch("MEKA01_ROOT", Meka01Importer::DEFAULT_SOURCE_ROOT),
      demo_teacher_code: ENV["DEMO_TEACHER_CODE"]).run!
    puts JSON.pretty_generate(batch.sync_report)
  end

  desc "Importe les cours, exercices et évaluations de N02, L01 et PC01 en relecture"
  task import_ci_pilot: :environment do
    batch = CiPilotImporter.new(source_root: ENV.fetch("MEKA01_ROOT", Meka01Importer::DEFAULT_SOURCE_ROOT),
      demo_teacher_code: ENV["DEMO_TEACHER_CODE"]).run!
    puts JSON.pretty_generate(batch.sync_report)
  end
end
