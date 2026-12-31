namespace :meka_v2 do
  desc "Vérifier les notes S de RC7. CONFIRM_S_SHA256 doit correspondre au fichier arbitré pour les importer."
  task import_complexity: :environment do
    importer = MekaV2::ComplexityImport
    pin = ENV["CONFIRM_S_SHA256"]

    ipa = ENV["INCLUDE_IPA"] == "1"
    raise ArgumentError, "Confirmation S incorrecte" if pin && pin != (ipa ? importer::IPA_SHA256 : importer::SHA256)

    puts JSON.pretty_generate(importer.new.run!(apply: pin.present?, include_ipa: ipa))
  end
end
