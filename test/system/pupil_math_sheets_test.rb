# frozen_string_literal: true

require "test_helper"
require_relative "../support/notebook_browser"
require_relative "../support/math_examples"

class PupilMathBrowserTest < ActiveSupport::TestCase
  include NotebookBrowser
  include MathExamples

  WIDTHS = [360, 390, 768, 1280].freeze
  # One representative for every starting layout, plus actions which
  # deliberately cannot be exercised by its first example.
  EXTRA = %w[via_ten compare_sums compare_parts rect_copy corner_copy compare_ones add_tens tenths two_parts ribbon_gap share_first retablir compare_first repartir repartir_entre_trois decrire_un_tirage siecle_date temps_long
             collect_together remove_empty turn make_pairs bird_change ruler_offset fine_ruler exact_part chercher_taux retour triangle_reports right_test angle_copy spot patron_cube can_net
             verifier_la_fermeture aligner_les_bords choisir_orientation
             taille classer_sans_exclure].freeze

  BATCHES.each_key do |batch|
    test "#{batch} on the pupil screen" do
      candidates = math_batch(batch).reject { |r| r["template"] == MekaV2::Pupil::BundlePage::TEMPLATE }
      rows = candidates.uniq { |r| component(r.dig("views", 0, "display")) }
      rows |= candidates.select { |r| EXTRA.include?(r["template"]) && r["kind"] == "variant" }.uniq { |r| r["template"] }
      cases = rows.each_with_index.map do |row, i|
        width = row["template"] == "compare_parts" ? WIDTHS.first : WIDTHS[i % WIDTHS.size]
        [row["id"], width, i.even? || row["kind"] == "variant" ? :demo : :success]
      end
      users = browser_profiles(cases, rows) { |study, row| pupil_inputs(study, row) }
      verify_profiles("pupil_math_sheets", users)
    end
  end

  test "a binary vote and its evidence survive a change of material" do
    groups = math_editions.select { |row| row.dig("demo", "threshold") == 2 }.group_by { |row| row["template"] }
    rows = %w[solid_or_flat remove_check collect_together compare_ribbons].map { |template| groups.fetch(template).last }
    rows << groups.values.flatten.find { |row| row["views"].any? { |view| view["role"] == "alternative" && view["slot"] == "concrete" } }
    cases = rows.zip([360, 1280, 360, 768, 390]).map { |row, width| [row.fetch("id"), width, :demo] }
    users = browser_profiles(cases, rows) { |study, row| pupil_inputs(study, row).merge(requireSwitch: true) }
    verify_profiles("pupil_math_sheets", users)
  end

  test "paper review of scale, landmarks and alternative representations" do
    cases = [
      ["M-CI-G07-REPEATBLOCK1", 360, :demo], ["M-CI-M01-COMPARERIBBONS1", 360, :demo],
      ["M-CE2-N03-ECART1", 360, :demo], ["M-CM1-G07-BAR1", 360, :demo],
      ["M-CM1-G02-LIR1", 360, :demo],
      ["M-CP2-M07-PAYER1", 360, :success], ["M-CM1-G02-ORI1", 1280, :demo],
      ["M-CE2-C03-AJUSTER1", 360, :demo], ["M-CE2-N03-ECART2", 1280, :success],
      ["M-CM2-N03-PART2", 360, :demo], ["M-CE1-N06-VIRGULE2", 360, :demo],
      ["M-CE2-N08-TRAVERSER2", 360, :demo]
    ]
    users = browser_profiles(cases, select_rows(cases, math_editions)) { |study, row| pupil_inputs(study, row) }
    verify_profiles("pupil_math_sheets", users)
  end

  test "paper review of retried answers with evidence, calendar marks and exact fractions" do
    cases = %w[M-CI-G05-SOLIDORFLAT1 M-CI-M05-FINDWEEKDAY1 M-CI-M01-CARRYLENGTH1 M-CI-N04-ETOILE
      M-CM2-N03-PART1 M-CM1-N05-TEST1 M-CM1-N05-TEST2@2].map { |id| [id, 360, :demo] }
    users = browser_profiles(cases, select_rows(cases, math_editions)) do |study, row|
      pupil_inputs(study, row).merge(requireSwitch: requested_materials(row).many?)
    end
    verify_profiles("pupil_math_sheets", users)
  end

  private

  def pupil_inputs(study, row)
    support = support_for(study)
    estimate = !!support.task.estimation
    if estimate
      study.observations = ["estimation:A"]
      support = support_for(study)
    end
    task = support.task
    expected = solution(task)
    threshold = row.dig("demo", "threshold")
    wrong = attempts(task).cycle.take(threshold)
    { answers: (wrong + [expected]).map { |answer| input(task, answer) },
      estimate: estimate, layout: support.notebook_page.plan[:base].display }
  end
end
