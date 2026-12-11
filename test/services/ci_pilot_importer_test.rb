require "test_helper"
require "tmpdir"

class CiPilotImporterTest < ActiveSupport::TestCase
  setup do
    @grade = GradeLevel.create!(code: "CI", name: "CI")
    maths = Subject.create!(code: "maths", name: "Mathématiques")
    lecture = Subject.create!(code: "lecture", name: "Lecture")
    Subject.create!(code: "critical_thinking", name: "Pensée critique")
    existing = Chapter.create!(grade_level: @grade, subject: maths, code: "BLOC-1", name: "Logique")
    @maths = existing.notions.create!(code: "N02", name: "Tri")
    old_chapter = Chapter.create!(grade_level: @grade, subject: lecture, code: "LEC-1", name: "Sons")
    @old_reading = old_chapter.notions.create!(code: "L01", name: "Sons d’attaque")
    @teacher = User.create!(code: "ENS-DEMO", email: "pilote@example.test", name: "Prof", role: "teacher",
      demo_account: true, password: "mot-de-passe-test")
    @root = Pathname(Dir.mktmpdir)
    CiPilotImporter::UNITS.each do |unit|
      directory = @root.join(unit.fetch(:directory))
      directory.mkpath
      CiPilotImporter::FILES.each_value do |filename|
        directory.join(filename).write("# #{unit.fetch(:code)} · Mon unité\n\nTexte pour #{filename}.\n")
      end
    end
  end

  teardown { FileUtils.remove_entry(@root) if @root&.directory? }

  test "imports three document sets, preserving previous missions and initial catalogue when a source changes" do
    importer = CiPilotImporter.new(source_root: @root, demo_teacher_code: @teacher.code)
    batch = importer.run!
    assert_equal 3, batch.sync_report.fetch("units").size
    assert_equal 9, batch.sync_report.dig("sections", "documents", "stored")
    assert_equal batch.id, importer.run!.id
    assert_equal 3, @teacher.assigned_missions.count
    assert_equal 3, CurriculumUnitVersion.count
    assert_empty TeacherReview.all
    assert_equal "Sons d’attaque", @old_reading.reload.name
    assert_not_equal @old_reading, CiPilotImporter.notion_for!(code: "L01", title: "Mon unité")

    original = CurriculumUnitVersion.find_by!(notion: @maths)
    assert_equal "to_review", original.status
    path = @root.join(original.source_paths.fetch("exercises"))
    previous_text = path.read
    path.write(previous_text + "Une autre consigne.\n")
    follow_up = importer.run!
    assert_not_equal batch, follow_up
    assert_equal 4, @teacher.assigned_missions.count
    assert_equal previous_text, original.reload.exercises
    assert_equal [ original.id ], Mission.find_by!(code: "CI-N02-V1").target_item_ids
    revised = CurriculumUnitVersion.find_by!(notion: @maths, version_number: 2)
    assert_equal [ revised.id ], Mission.find_by!(code: "CI-N02-V2").target_item_ids
    assert_not_equal original.content_sha256, revised.content_sha256
    assert_equal path.read, revised.exercises
  end

  test "rolls back every version if the final mission code already refers to a different target" do
    Mission.create!(code: "CI-PC01-V1", title: "Mission existante", notion: @maths, mission_type: "review_exercises")
    assert_raises(ArgumentError) { CiPilotImporter.new(source_root: @root).run! }
    assert_empty CurriculumUnitVersion.all
    assert_empty ImportBatch.all
    assert_nil Chapter.find_by(code: "LECTURE-CI")
  end

  test "assigns exclusively to an explicitly selected local demo teacher" do
    CiPilotImporter.new(source_root: @root).run!
    assert_empty MissionAssignment.all
    @teacher.update!(demo_account: false)
    assert_raises(ActiveRecord::RecordNotFound) do
      CiPilotImporter.new(source_root: @root, demo_teacher_code: @teacher.code).run!
    end
    assert_empty MissionAssignment.all
  end
end
