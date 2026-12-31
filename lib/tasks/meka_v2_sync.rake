namespace :meka_v2 do
  namespace :sft do
    desc "Lister les autorisations SFT touchées. ADMIN_ID et CONFIRM_SFT_SUSPEND_SHA256 pour suspendre ce seul périmètre."
    task suspend: :environment do
      sync = MekaV2::CatalogueSync.new
      pin = ENV["CONFIRM_SFT_SUSPEND_SHA256"]
      result = if pin.present?
        sync.suspend!(actor: User.find(ENV.fetch("ADMIN_ID")), expected_sha256: pin)
      else
        sync.preview.slice(:sft_to_suspend, :suspension_sha256)
      end
      puts JSON.pretty_generate(result)
    end
  end

  desc "Comparer les éditions scellées. Pour appliquer, renseigner ADMIN_ID et CONFIRM_SYNC_SHA256."
  task sync: :environment do
    sync = MekaV2::CatalogueSync.new
    result = if ENV["CONFIRM_SYNC_SHA256"].present?
      sync.apply!(actor: User.find(ENV.fetch("ADMIN_ID")), expected_sha256: ENV.fetch("CONFIRM_SYNC_SHA256"))
    else
      sync.preview
    end
    puts JSON.pretty_generate(result)
  end
end
