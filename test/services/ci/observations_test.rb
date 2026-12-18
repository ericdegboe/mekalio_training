require "test_helper"
require_relative "service_support"

class Ci::ObservationsTest < ActiveSupport::TestCase
  include Ci::ServiceSupport
  setup { @child = child_for_test }

  def attempt(owner: @child, subject: "lecture", campaign: nil, tool: "frise_recit", reveal: false)
    owner.attempts.create!(subject: subject, campaign: campaign, unit: "L01", skill: "L01.1",
      item_code: "L01.1-PRAC-1", kind: campaign ? "FREE" : "PRAC", number: reveal ? 4 : 1,
      turn: SecureRandom.hex, outcome: reveal ? "demonstrated" : "retry",
      intervention: { selected: { name: tool, reveal: reveal, data: {} } })
  end

  test "acknowledged positions are idempotent, gaps and conflicting tabs cannot overwrite a gesture" do
    a = attempt
    other_tab = Ci::Attempt.find(a.id)
    a.observe!("frise_recit", "affiche", nil, 0)
    other_tab.observe!("frise_recit", "affiche", nil, 0)
    a.observe!("frise_recit", "reecouter_etape", 2, 1)
    other_tab.observe!("frise_recit", "reecouter_etape", 2, 1)
    assert_raises(Ci::Answer::Stale) { other_tab.observe!("frise_recit", "reecouter_etape", 1, 1) }
    assert_raises(Ci::Answer::Stale) { a.observe!("frise_recit", "reecouter_etape", 3, 3) }
    other_tab.observe!("frise_recit", "reecouter", "question", 2)
    assert_equal [nil, 2, "question"], a.reload.observations.pluck("value")
  end

  test "a new attempt closes only its own child, subject and campaign, even for a demonstration" do
    normal = attempt
    demo = attempt(campaign: Ci::Replay::CAMPAIGN, subject: "pensee", tool: "permuter_vues", reveal: true)
    attempt(owner: @child.family.children.create!(nickname: "Autre enfant"))
    attempt(subject: "maths", tool: "doigts")
    attempt(campaign: Ci::Replay::CAMPAIGN)
    normal.observe!("frise_recit", "affiche", nil, 0)
    normal.observe!("frise_recit", "reecouter_etape", 1, 1)
    demo.observe!("permuter_vues", "affiche", nil, 0)
    demo.observe!("permuter_vues", "revoir_solution", 1, 1)
    demo.observe!("permuter_vues", "expliquer_solution", 1, 2)
    attempt
    normal.observe!("frise_recit", "reecouter_etape", 1, 1) # Lost acknowledgement.
    assert_raises(Ci::Answer::Stale) { normal.observe!("frise_recit", "reecouter_etape", 2, 2) }
    demo.observe!("permuter_vues", "reecouter_consigne", 1, 3)
    attempt(campaign: Ci::Replay::CAMPAIGN, subject: "pensee", tool: "permuter_vues")
    assert_raises(Ci::Answer::Stale) { demo.observe!("permuter_vues", "revoir_solution", 1, 4) }
    assert_equal 2, normal.reload.observations.size
    assert_equal 4, demo.reload.observations.size
  end

  test "arbitrary names, premature solutions and other tools cannot enter memory" do
    a = attempt
    a.observe!("frise_recit", "affiche", nil, 0)
    %w[affiche reecouter_le_secret choisir_syllabe grouper suivre_modele].each do |action|
      assert_raises(Ci::Answer::Invalid) { a.observe!("frise_recit", action, 1, 1) }
    end
    assert_raises(Ci::Answer::Invalid) { a.observe!("rail_fusion", "fusionner", 1, 1) }
    assert_equal ["affiche"], a.reload.observations.pluck("action")
    assert_equal 0, Ci::Memory.new(@child, "lecture").stats.dig(a.skill, "frise_recit", :used)
    a.observe!("frise_recit", "reecouter_etape", 1, 1)
    assert_equal 1, Ci::Memory.new(@child, "lecture").stats.dig(a.skill, "frise_recit", :used)
  end

  test "each tool in the live catalogue has an event vocabulary including every challenge mode" do
    rules = Ci::WorkshopEvents
    { "lecture" => [Ci::LectureTools, rules::LECTURE.keys],
      "pensee" => [Ci::PenseeTools, rules::PENSEE.keys],
      "maths" => [Ci::MathsTools, rules::MATHS.keys + ["petit_defi"]] }.each do |subject, (factory, names)|
      tools = Ci::Catalog.units(subject).flat_map do |unit|
        unit[:skills].flat_map do |skill|
          skill[:items].flat_map { |item| factory.options(unit: unit, skill: skill, item: item, role: "FREE") }
        end
      end
      assert_equal tools.pluck(:name).uniq.sort, names.sort
      next unless subject == "maths"
      modes = tools.filter_map { |tool| tool.dig(:data, :mode) if tool[:name] == "petit_defi" }
      assert_equal modes.uniq.sort, rules::CHALLENGES.keys.sort
      rules::CHALLENGES.each do |mode, target|
        selected = { "name" => "petit_defi", "data" => { "mode" => mode } }
        rules::MATHS[target].each { |action| assert rules.allowed?(subject, selected, action) }
        assert rules.allowed?(subject, selected, "recommencer")
        refute rules.allowed?(subject, selected, "placer_ballon")
      end
    end
  end

  test "dynamic button choices and demonstration-only gestures are checked against their workshop" do
    cases = {
      "lecture" => { "bande_syllabes" => %w[poser_barrette_mot poser_jeton_syllabe],
        "cartes_lettres_sons" => %w[comparer_casse observer_carte],
        "ordonner_images" => %w[placer_image], "phrase_a_trous" => %w[ordonner_etiquettes],
        "rail_fusion" => %w[poser_lettre choisir_syllabe fusionner] },
      "pensee" => { "rejouer_film_3_temps" => %w[instant_film],
        "separer_photo_et_bulles" => %w[histoire], "rappeler_objet_unique" => %w[supposer_cachette],
        "surligner_zone_encore_cachee" => %w[observer_cachette] },
      "maths" => { "boite_dix" => %w[placer_mangue case_mangue], "fagots" => %w[ajouter retirer grouper] }
    }
    cases.each do |subject, methods|
      methods.each do |name, actions|
        selected = { "name" => name, "data" => { "mode" => "bridge" } }
        actions.each { |action| assert Ci::WorkshopEvents.allowed?(subject, selected, action) }
        if subject == "lecture"
          refute Ci::WorkshopEvents.allowed?(subject, selected, "suivre_modele")
          assert Ci::WorkshopEvents.allowed?(subject, selected.merge("reveal" => true), "suivre_modele")
        elsif subject == "pensee"
          refute Ci::WorkshopEvents.allowed?(subject, selected, "revoir_solution")
          assert Ci::WorkshopEvents.allowed?(subject, selected.merge("reveal" => true), "revoir_solution")
        end
      end
    end
  end
end
