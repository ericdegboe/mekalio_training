module KonibenchSetup
  def prepare_banks
    MekaV2::Bootstrap.grades!
    Konibench::BankImporter.new.run!
  end
end
