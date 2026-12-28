require "test_helper"
require "capybara"
require_relative "../support/konibench_run_setup"

class KonibenchStep2Test < ActiveSupport::TestCase
  include KonibenchRunSetup

  test "desktop inspection and blind submission in both themes" do
    with_export(audit: true) do
      run = import_campaign
      item = session_execution
      password = SecureRandom.hex(16)
      users = %w[admin reviewer].index_with do |role|
        User.create!(role: role, email: "kb-view-#{role}@example.test", name: "Équipe pédagogique", password: password)
      end
      Capybara.server = :puma, { Silent: true }
      server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
      settings = { port: server.port, password: password, emails: users.transform_values(&:email),
        run: run.id, execution: item.id, blind: Konibench::BlindQueue.token(item) }
      output, error, result = Open3.capture3("node", Rails.root.join("test/system/konibench_step2.cjs").to_s,
        stdin_data: settings.to_json)
      assert result.success?, error.gsub(password, "[…]").first(1900)
      puts output
      review = Konibench::BlindQueue.new(users["reviewer"]).own_reviews.sole
      assert_equal item.id, review.execution_id
      assert_equal "Une explication adaptée.", review.justification
      assert_equal 100, review.score_pct
    end
  end
end
