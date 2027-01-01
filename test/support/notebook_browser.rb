# frozen_string_literal: true

require "capybara"
require "open3"
require_relative "notebook_examples"
require_relative "notebook_inventory"

module NotebookBrowser
  include NotebookExamples
  include NotebookInventory

  def select_rows(cases, inventory)
    cases.map do |id, _, _|
      row = inventory.find { |entry| entry["id"] == id || (entry["kind"] == "reference" && entry["exercise"] == id) }
      assert row, id
      row
    end
  end

  def browser_profiles(cases, rows)
    cards = notebook_cards(rows.first.fetch("subject"), rows.pluck("unit").uniq)
    cases.zip(rows).map do |(name, width, path), row|
      card = cards.fetch(row["exercise"])
      child = pilot_family(name.tr("@", "-").downcase, [card])
      child.update!(grade: row["grade"], auto_read: true)
      study = child.studies.sole
      study.update!(resolved_variant: edition(card, row))
      data = { name: name, width: width, grade: row["grade"], demo: path == :demo,
        path: Rails.application.routes.url_helpers.practice_eleve_unit_path(card.curriculum_unit), email: child.family.email,
        threshold: row.dig("demo", "threshold") }
      data.merge(yield(study, row))
    end
  end

  def verify_profiles(script, users)
    Capybara.server = :puma, { Silent: true }
    server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
    data = { port: server.port, users: users, password: PASSWORD }
    output, error, result = Open3.capture3("node", Rails.root.join("test/system/#{script}.cjs").to_s, stdin_data: data.to_json)
    assert result.success?, error.gsub(PASSWORD, "[…]").first(2300)
    assert_equal users.size, JSON.parse(output)
    users.each do |user|
      study = Pupil::Family.find_by!(email: user[:email]).profiles.sole.studies.sole
      assert_equal user[:demo] ? "demonstration" : "summary", study.phase, user[:name]
      assert_equal user[:demo] ? user[:threshold] : 1, study.errors_count, user[:name]
    end
  end
end
