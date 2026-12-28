namespace :meka_v2 do
  namespace :sft do
    desc "Contrôler les 60 pilotes et les 18 unités mémoire, sans écrire"
    task preview: :environment do
      puts JSON.pretty_generate(MekaV2::SftRelease.new.preview)
    end

    desc "Signer le manifeste après accord écrit, sans activer les exercices"
    task prepare: :environment do
      digest = MekaV2::SftRelease.new.prepare!(actor: User.find(ENV.fetch("ADMIN_ID")),
        selection_sha256: ENV.fetch("SELECTION_SHA256"), reason: ENV.fetch("REASON"),
        authorization: ENV.fetch("AUTHORIZATION"))
      puts "Manifeste signé et inactif. Empreinte à épingler dans TrainingPolicy::MANIFEST_SHA256"
      puts digest
    end

    desc "Approuver et autoriser seulement les 60 révisions du manifeste signé et épinglé"
    task activate: :environment do
      result = MekaV2::SftRelease.new.activate!(actor: User.find(ENV.fetch("ADMIN_ID")),
        manifest_sha256: ENV.fetch("MANIFEST_SHA256"))
      puts JSON.pretty_generate(result)
    end
  end
end
