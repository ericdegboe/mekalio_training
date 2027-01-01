require "test_helper"
require "capybara"
require "open3"
require "tmpdir"

class PrimaryCatalogueTest < ActiveSupport::TestCase
  include Rails.application.routes.url_helpers

  WITNESSES = {
    "CI" => %w[M-CI-C01 R-CI-T02 CT-CI-A01],
    "CP2" => %w[M-CP2-N01 R-CP2-F04 CT-CP2-A01],
    "CE1" => %w[M-CE1-C01 R-CE1-F02 CT-CE1-A01],
    "CE2" => %w[M-CE2-C01 R-CE2-C01 CT-CE2-A01],
    "CM1" => %w[M-CM1-C01 R-CM1-C01 CT-CM1-A01],
    "CM2" => %w[M-CM2-C01 R-CM2-D01 CT-CM2-A01]
  }.freeze

  test "primary review shows the original local readers and PDF previews in the light desktop theme" do
    password = SecureRandom.hex(18)
    user = User.create!(name: "Relecture primaire", email: "primary-#{SecureRandom.hex(8)}@example.test", password: password)
    MekaV2::Importer.new.run!
    if ENV["MEKA_PRIMARY_WITNESSES"].present?
      codes = ENV.fetch("MEKA_PRIMARY_WITNESSES").split(",")
    else
      codes = WITNESSES.values.flatten + %w[R-CM2-T08 M-CM2-G12]
    end
    records = codes.map do |code|
      unit = CurriculumUnit.find_by!(code: code)
      lesson = unit.lessons.sole
      exercises = unit.exercises.order(MekaV2::Classroom::EXERCISE_ORDER).to_a
      exercise = exercises.first
      { code: code, unit: admin_record_path("units", unit), exercise: admin_record_path("exercises", exercise),
        exerciseCode: exercise.code, order: exercises.pluck(:code), optional: unit.optional?,
        hold: code == "R-CP2-F04", course: MekaV2::SealedReader.course_routes(lesson)&.values&.first,
        route: MekaV2::SealedReader.exercise_route(exercise), drawing: MekaV2::SealedReader.reading_svg(exercise).present?,
        capture: %w[M-CP2-N01 M-CE2-C01 R-CP2-F04 R-CE1-F02 CT-CM2-A01].include?(code) }
    end
    Capybara.server = :puma, { Silent: true }
    server = Capybara::Server.new(Rails.application, host: "127.0.0.1").boot
    pages = { "Catalogue" => admin_catalogue_path, "Synthèse" => admin_catalogue_overview_path,
      "Validations" => admin_catalogue_validations_path,
      "Brouillons" => admin_catalogue_path(kind: "exercises", status: "draft"),
      "Réserve audio" => admin_record_path("exercises", Exercise.find_by!(code: "R-CI-P10-E06"), validation: 1, anchor: "validation"),
      "Pilote suspendu" => admin_record_path("exercises", Exercise.find_by!(code: "CE1-CT-OPINIONA"), validation: 1, anchor: "validation"),
      "Justificatif" => admin_record_path("exercises", Exercise.find_by!(code: "R-CM2-C07-E06"), validation: 1, anchor: "validation"),
      "Graphe 2D" => admin_knowledge_path(vue: "2d"), "Graphe 3D" => admin_knowledge_path(vue: "3d"),
      "Bibliothèque SVG" => admin_svg_library_path }
    MekaV2::Sources::GRADES.each do |grade|
      pages["Classe #{grade}"] = admin_class_path(grade)
      MekaV2::Sources::NAMES.each_key do |subject|
        pages["#{grade} · #{subject}"] = admin_class_path(grade, subject: subject)
      end
    end
    proofs = MekaV2::ReviewEvidence.new
    signed = proofs.previous_entries
    obsolete = Exercise.order(:code).pluck(:code, :revision, Arel.sql("exercises.provenance->>'revision'")).filter_map do |code, revision, source|
      receipt = signed.fetch(code)
      code if receipt.revision != revision || receipt.source != source
    end
    assert_equal 3294, signed.size
    # Recompute from the sealed files, independently of the synchronizer.
    # A fresh import also needs a review when only a retry has changed.
    read_retries = lambda do |folder|
      file = JSON.parse(folder.join("variants.json").binread)
      (file["models"] || file.fetch("variants")).to_h do |model|
        choices = model.fetch("versions").map { |v| v.except("model_sha256") }
        assert_equal 3, choices.size
        [model.fetch("reference_id"), choices]
      end
    end
    changes = MekaV2::CatalogueEditions.index.flat_map do |unit, entries|
      prefix, grade = unit.split("-")
      subject = { "M" => "MATH", "R" => "READ", "CT" => "CT" }.fetch(prefix)
      current = MekaV2::Sources.units(subject, grade).join(unit)
      (entries.map(&:folder) + [current]).map(&read_retries).each_cons(2).flat_map do |prev, now|
        assert_equal prev.keys.sort, now.keys.sort
        prev.keys.select { |id| prev.fetch(id) != now.fetch(id) }
      end
    end
    retry_only = changes.uniq - obsolete
    cases = {
      "M-CM1-P02" => "M-CM1-P02-VIRGULE2",
      "M-CM1-P01" => "M-CM1-P01-VIRGULE2",
      "M-CM2-G17" => "M-CM2-G17-SENS2"
    }
    expected = cases.slice(*MekaV2::CatalogueEditions.index.keys).values
    expected += %w[
        M-CE1-N02-CENTAINES2 M-CM1-N01-LIRE1 M-CM2-G13-PREVISION2 M-CM2-N03-CENT2
        M-CP2-C01-CHANGE1 M-CP2-C01-CHANGE2 M-CP2-C01-SEULS1 M-CP2-C01-SEULS2
        R-CE1-F01-E02 R-CE1-F01-E04 R-CE1-F01-E06 R-CI-C03-E03
        R-CI-C03-E05
      ] if MekaV2::CatalogueEditions.index.key?("M-CI-G02")
    assert_equal expected.sort, retry_only.sort
    assert_equal (obsolete + retry_only).sort, proofs.entries.values.select { |e| e.digest == MekaV2::ReviewEvidence::RC7_SHA }.map(&:code).sort
    obsolete = %w[R-CI-P06-E06 R-CI-P07-E06 R-CI-P08-E05 R-CI-P08-E06 R-CI-P09-E04 R-CI-P09-E05 R-CI-P10-E06]
    config = { obsolete: obsolete, port: server.port, email: user.email, password: password, records: records, pages: pages,
      screenshots: ENV["MEKA_PRIMARY_SCREENSHOTS"] }
    output, error, status = Open3.capture3("node", "script/check_primary_catalogue.cjs", stdin_data: config.to_json)
    puts output
    assert status.success?, error.gsub(password, "[…]").first(3000)
    assert_equal pages.size + records.size * 2, JSON.parse(output.lines.last).fetch("passed")
  end
end
