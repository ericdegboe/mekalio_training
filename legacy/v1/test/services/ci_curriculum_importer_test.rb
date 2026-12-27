require "test_helper"
require "tmpdir"

class CiCurriculumImporterTest < ActiveSupport::TestCase
  STANDARD_FILES = %w[01_support_de_cours.md 02_exercices.md 03_evaluations.md].freeze
  M01_FILES = {
    "course" => %w[01_carte_notions_et_invariants.md 02_methodes_et_parcours.md],
    "exercises" => %w[03_banque_fiches_entrainement.md],
    "assessment" => %w[04_exercices_verification_reserves.md 05_bilan_et_passage_m02.md 06_tableau_couverture_et_avis_enseignant.md]
  }.freeze

  setup do
    @root = Pathname(Dir.mktmpdir)
    grade = GradeLevel.create!(code: "CI", name: "CI")
    maths = Subject.create!(code: "maths", name: "Mathématiques")
    Subject.create!(code: "lecture", name: "Lecture")
    Subject.create!(code: "critical_thinking", name: "Pensée critique")
    Meka01Importer::BLOCS_CI_MATHS.each do |bloc|
      chapter = grade.chapters.create!(subject: maths, code: bloc.fetch(:code), name: bloc.fetch(:name))
      bloc.fetch(:notions).each { |code| chapter.notions.create!(code: code, name: "Mathématiques #{code}") }
    end

    @expected_codes = []
    { "M" => ["programme/niveaux", 22], "L" => ["programme/lecture_ci/unites", 12],
      "PC" => ["programme/pensee_critique_ci/unites", 12] }.each do |prefix, (base, count)|
      1.upto(count) do |number|
        code = format("%s%02d", prefix, number)
        @expected_codes << code
        directory = @root.join(base, code)
        directory.mkpath
        files = code == "M01" ? M01_FILES.values.flatten : STANDARD_FILES
        files.each do |filename|
          heading = code == "M01" ? "# #{filename.first(2)} — Document de `M01`" : "# #{code} · Unité #{number}"
          directory.join(filename).write("#{heading}\n\nTexte de #{code} pour #{filename}.\n")
        end
      end
    end
  end

  teardown { FileUtils.remove_entry(@root) if @root&.directory? }

  test "completes the existing three-unit pilot once and preserves all six N01 sources" do
    pilot_receipt = CiPilotImporter.new(source_root: @root).run!
    pilot_rows = CurriculumUnitVersion.order(:id).pluck(:id, :notion_id, :content_sha256)
    pilot_missions = Mission.order(:id).pluck(:id, :code, :target_item_ids)
    importer = CiCurriculumImporter.new(source_root: @root)
    receipt = nil
    assert_difference(["CurriculumUnitVersion.count", "Mission.count"], 43) { receipt = importer.run! }
    assert_equal @expected_codes.sort, receipt.sync_report.fetch("units").pluck("code").sort
    sections = receipt.sync_report.fetch("sections")
    assert_equal [46, 138, 46], %w[units documents missions].map { |section| sections.fetch(section).fetch("stored") }
    assert_equal({ "to_review" => 46 }, CurriculumUnitVersion.group(:status).count)
    assert_equal @expected_codes.sort, CurriculumUnitVersion.joins(:notion).pluck("notions.code").sort
    assert_equal pilot_rows, CurriculumUnitVersion.where(id: pilot_rows.map(&:first)).order(:id).pluck(:id, :notion_id, :content_sha256)
    assert_equal pilot_missions, Mission.where(id: pilot_missions.map(&:first)).order(:id).pluck(:id, :code, :target_item_ids)

    m01 = CurriculumUnitVersion.joins(:notion).find_by!(notions: { code: "M01" })
    M01_FILES.each do |section, filenames|
      paths = filenames.map { |name| "programme/niveaux/M01/#{name}" }
      assert_equal paths, Array(m01.source_paths.fetch(section))
      assert_equal paths.map { |path| @root.join(path).read }.join("\n\n"), m01.public_send(section)
    end
    assert_no_difference(["CurriculumUnitVersion.count", "Mission.count", "ImportBatch.count"]) do
      assert_equal receipt.id, importer.run!.id
      assert_equal pilot_receipt.id, CiPilotImporter.new(source_root: @root).run!.id
    end
  end

  test "missing final assessment leaves the original pilot available and creates no partial curriculum" do
    CiPilotImporter.new(source_root: @root).run!
    @root.join("programme/pensee_critique_ci/unites/PC12/03_evaluations.md").write("# PC12 · Bilan\n")
    assert_no_difference(["CurriculumUnitVersion.count", "Mission.count", "ImportBatch.count", "Notion.count"]) do
      assert_raises(ArgumentError) { CiCurriculumImporter.new(source_root: @root).run! }
    end
    assert_equal %w[L01 M02 PC01], CurriculumUnitVersion.joins(:notion).pluck("notions.code").sort
  end
end
