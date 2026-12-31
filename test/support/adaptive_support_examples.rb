# frozen_string_literal: true

require "tmpdir"
require_relative "reviewed_catalogue"

module AdaptiveSupportExamples
  include ReviewedCatalogue
  POLICY = MekaV2::TrainingPolicy
  ADAPTER = MekaV2::Pupil::ContractAdapter
  UNITS = { "P03" => "M-CI-N07", "P06" => "R-CI-D06", "P11" => "M-CP2-C02", "P18" => "R-CP2-T02",
    "P22" => "M-CE1-M06", "P29" => "CT-CE1-A02", "P35" => "M-CE2-N07", "P38" => "R-CE2-T02",
    "P44" => "M-CM1-G03", "P50" => "CT-CM1-L01", "P57" => "R-CM2-L05", "P60" => "CT-CM2-O02" }.freeze
  PASSWORD = "Exercice local hors ligne"

  def pilot_admin
    @pilot_admin ||= User.create!(email: "atelier@example.test", name: "Atelier", password: PASSWORD, role: "admin")
  end

  def pilot_exercise(id)
    pilot_admin
    unit = UNITS.fetch(id)
    code = MekaV2::Pupil::AdaptiveSupport::PILOTS.fetch(id).first
    prefix, grade = unit.split("-")
    subject = { "M" => "MATH", "R" => "READ", "CT" => "CT" }.fetch(prefix)
    # These positive SFT examples refer to the exact signed release. A new
    # revision must never borrow the authorization of the historical example.
    unless Exercise.exists?(code: code)
      with_reviewed_catalogue { MekaV2::Importer.new(subject: subject, grade: grade, lot: unit).run! }
    end
    exercise = Exercise.find_by!(code: code)
    assert_equal POLICY.proposal["exercises"].fetch(code), exercise.revision
    exercise
  end

  # Keep the actual signature, eligibility, approval and digest checks active
  # in the HTTP tests. All records and the temporary release are test-only.
  def with_pilot_release(*cards)
    raise "Test uniquement" unless Rails.env.test? && ApplicationRecord.connection.current_database == "meka_v2_test"
    plan = POLICY.proposal
    signed = { "environment" => "test", "schema" => "meka.sft-release/1", "admin_id" => pilot_admin.id,
      "authorization" => "Atelier en test", "reason" => "Essai local", "exercises" => plan["exercises"],
      "reserved_memory_probe_units" => plan["memory_probe"].keys.sort, "selection_sha256" => POLICY::PROPOSAL_SHA256,
      "version" => plan["version"] }
    signed["signature"] = POLICY.signature(signed)
    Dir.mktmpdir do |dir|
      path = Pathname(dir).join("test.json")
      path.write(signed.to_json)
      stub_const(POLICY, :MANIFEST, path) do
        stub_const(POLICY, :MANIFEST_SHA256, Digest::SHA256.file(path).hexdigest) do
          cards.each do |exercise|
            approval = { "revision" => exercise.revision, "actor_id" => pilot_admin.id, "reason" => signed.fetch("reason") }
            exercise.update_columns(status: "approved", training_allowed: true,
              review_levels: exercise.review_levels.merge("approved" => approval))
            assert POLICY.authorized?(exercise)
          end
          yield
        end
      end
    end
  end

  def pilot_family(name, exercises)
    family = Pupil::Family.create!(email: "atelier-#{name}@example.test", password: PASSWORD, consented_at: Time.current)
    child = family.profiles.create!(nickname: "Maya", grade: "CI", auto_read: false)
    exercises.each do |exercise|
      child.studies.create!(curriculum_unit: exercise.curriculum_unit, exercise: exercise, seen_ids: [exercise.id])
    end
    child
  end
end
