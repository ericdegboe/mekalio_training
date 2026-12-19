# frozen_string_literal: true

# RAILS_ENV=test bin/rails runner script/check_meka_browser.rb
# Local Playwright installation required. The browser uses a fresh profile.
raise "Base de test requise" unless Rails.env.test? && ActiveRecord::Base.connection_db_config.database.end_with?("_test")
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
