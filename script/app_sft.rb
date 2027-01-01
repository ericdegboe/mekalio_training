# frozen_string_literal: true

# bin/rails runner script/app_sft.rb
# The child is an unsaved Study. Only this runner binds it to the isolated
# test database. Exercise and release checks use the read-only catalogue.
abort "Ce script nécessite Rails en développement local." unless Rails.env.development?

output = STDOUT.dup
output.sync = true
STDOUT.reopen(STDERR)
Rails.logger = ActiveSupport::Logger.new(STDERR, level: Logger::WARN)
Pupil::Study.establish_connection(:test)
catalogue = ApplicationRecord.connection
sandbox = Pupil::Study.connection
abort "Bases locales incompatibles" unless catalogue.current_database == "meka_v2_development" &&
  sandbox.current_database == "meka_v2_test"
[catalogue, sandbox].each { |connection| connection.execute("SET default_transaction_read_only = on") }

STDIN.each_line do |line|
  response = nil
  begin
    request = JSON.parse(line)
    ApplicationRecord.while_preventing_writes do
      Pupil::Study.transaction(requires_new: true) do
        sandbox.select_value("SELECT 1")
        response = MekaV2::Pupil::ContractAdapter.call(request)
        raise ActiveRecord::Rollback
      end
    end
  rescue JSON::ParserError
    response = { version: MekaV2::Pupil::ContractAdapter::VERSION, state: "blocked", reason: "JSON invalide" }
  rescue StandardError => error
    warn "Rejeu interrompu (#{error.class}) · #{error.backtrace.find { |path| path.include?(Rails.root.to_s) }}"
    response = { version: MekaV2::Pupil::ContractAdapter::VERSION, state: "blocked", reason: "Rejeu impossible" }
  end
  output.puts(JSON.generate(response))
end
