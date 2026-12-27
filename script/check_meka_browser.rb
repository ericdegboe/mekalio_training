# frozen_string_literal: true

# RAILS_ENV=test bin/rails runner script/check_meka_browser.rb
# Local Playwright installation required. The browser uses a fresh profile.
raise "Base de test requise" unless Rails.env.test? && ActiveRecord::Base.connection_db_config.database.end_with?("_test")
# A scoped admin review must never fall through to the pupil signup and
# touch tests below. Keep all browser settings in the dedicated admin test.
if (scope = ENV["MEKA_MATH_SCOPE"].presence)
  raise "Vague admin non prise en charge · #{scope}" unless scope == MekaV2::Sources::MATCHING_RELEASE
  Dir.chdir(Rails.root) do
    exec(RbConfig.ruby, "bin/rails", "test", "test/system/meka_v2_admin_test.rb")
  end
end

require "capybara"
ActionController::Base.allow_forgery_protection = true
Capybara.server = :puma, { Silent: true }
server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
email = "test-#{SecureRandom.hex(12)}@example.invalid"
begin
  ok = system("node", Rails.root.join("script/check_meka_browser.cjs").to_s, server.port.to_s, email)
  abort "Échec du contrôle navigateur" unless ok
ensure
  Ci::Family.find_by(email: email)&.destroy!
end
