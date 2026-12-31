# frozen_string_literal: true

require "test_helper"
require "zlib"

# Compare an ordinary fresh import to the archived edition and the approved
# blind review. Importing the catalogue must never grant training rights.
class PilotCatalogueTest < ActiveSupport::TestCase
  ROOT = MekaV2::Sources::ROOT.join("correctifs/pilote_sft_4")
  PIN = "f191de1a9d0dca14e95c53b583e3ea0e4c8da897b4411bfc7debea11590f7bf9"
  PILOT = { "R-CE1-C07" => "R-CE1-C07-E02", "CT-CE2-A02" => "CE2-CT-ENOUGHB",
            "CT-CE2-I02" => "CE2-CT-FACTORA", "CT-CM1-L01" => "CM1-CT-REASONA" }.freeze

  test "four sealed corrections preserve all 96 keys and never grant training" do
    assert Rails.env.test?
    assert_equal "meka_v2_test", ApplicationRecord.connection.current_database
    MekaV2::Sources.inventory(ROOT.join("SHA256SUMS"), PIN).each do |name, sha|
      MekaV2::Sources.checked_bytes(ROOT, name, sha)
    end
    MekaV2::Sources::PRE_PILOT.each do |subject, digest|
      name = MekaV2::Sources.catalogue(subject).basename.to_s
      archive = ROOT.join("revision", "#{name}.sha256.gz")
      assert_equal digest, Digest::SHA256.hexdigest(Zlib::GzipReader.open(archive, &:read))
      assert_equal digest, MekaV2::Sources.sha(MekaV2::Sources.catalogue(subject).join("compatibility/pilote_4_initial/SHA256SUMS"))
      refute_equal digest, MekaV2::Sources::MANIFESTS.fetch(name)
    end
    @blind = JSON.parse(ROOT.join("aveugle.json").read)
    @proofs = MekaV2::ReviewEvidence.new
    @decisions = []
    @revisions = []
    password = SecureRandom.hex(18)
    admin = User.create!(name: "Relecture pilote", email: "pilote-local@example.test", role: "admin", password: password)
    PILOT.each do |unit, pilot|
      subject = unit.start_with?("R-") ? "READ" : "CT"
      grade = unit.split("-")[1]
      folder = MekaV2::Sources.catalogue(subject)
      candidate = MekaV2::Sources.units(subject, grade).join(unit)
      previous = folder.join("compatibility/pilote_4_initial", candidate.relative_path_from(folder))
      MekaV2::Importer.new(subject: subject, grade: grade, lot: unit).run!
      imported = CurriculumUnit.find_by!(code: unit)
      assert_equal 6, imported.exercises.count
      assert_equal 6, imported.exercises.where(status: "draft", training_allowed: false, publication_allowed: false).count
      assert_equal 2, imported.lessons.sole.version_number
      candidate.children.each do |file|
        next unless file.file?
        assert_equal MekaV2::Sources.sha(ROOT.join("revision", unit, file.basename)), MekaV2::Sources.sha(file)
      end
      compare_package(imported, previous, candidate)
      assert_equal MekaV2::TrainingPolicy.proposal.fetch("exercises").fetch(pilot),
        @revisions.find { |row| row[:code] == pilot }.fetch(:candidat)
      check_correction(imported, pilot)
    end
    assert_equal 96, @decisions.size
    assert_equal 18, @revisions.count { |row| row[:avant] != row[:candidat] }
    assert_equal 48, @decisions.count { |row| row[:public_modifie] }
    assert_empty @blind
    if ENV["MEKA_PILOT_4_OUTPUT"]
      folder = Pathname(ENV.fetch("MEKA_PILOT_4_OUTPUT")).realpath
      assert_equal folder.parent.join("pg").to_s, ApplicationRecord.connection.select_value("SHOW data_directory")
      folder.join("revisions.json").write(JSON.pretty_generate({ revisions: @revisions, controles: @decisions }) + "\n")
      if ENV["MEKA_PILOT_4_CHROME"] == "1"
        require_relative "../../support/pilot_catalogue_browser"
        PilotCatalogueBrowser.check!(admin, password, PILOT, folder)
      end
    end
  end

  private

  def compare_package(unit, source, target)
    originals = MekaV2::Document.compile(MekaV2::Sources.json(source.join("v2_batch.json")))
    before = MekaV2::Sources.json(source.join("variants.json"))
    after = MekaV2::Sources.json(target.join("variants.json"))
    review = unit.subject == "CT" ? "tasks" : "references"
    prior_refs, new_refs = [source, target].map { |dir| MekaV2::Sources.json(dir.join("review.json")).fetch(review) }
    models = unit.subject == "CT" ? "models" : "variants"
    unit.exercises.order(:code).each do |card|
      previous = originals.fetch(card.code)
      assert_equal card.revision, Meka::Exercise.digest(card.payload)
      assert_not MekaV2::TrainingPolicy.authorized?(card)
      entry = @proofs.entries.fetch(card.code)
      assert_equal ["pilote-4-rc1", "Gemini"], entry.receipt.values_at("lot", "reviewer")
      assert_equal 4, entry.answers.size
      assert_equal Meka::Exercise.digest(previous), entry.reconciliation["rails_before"]
      assert_equal 2, card.version_number
      assert entry.matches?(unit.code, card.provenance.fetch("revision"), card.revision, 2)
      refute entry.matches?(unit.code, card.provenance.fetch("revision"), card.revision, 1)
      @proofs.verify_answers!(card)
      assert MekaV2::Pupil::SealedVariant.new(card).resolve(nil), card.code
      old, fresh = [before, after].map { |bundle| bundle.fetch(models).find { |m| m.fetch("reference_id") == card.code } }
      assert_equal old.fetch("reference_seed"), fresh.fetch("reference_seed")
      assert_equal fresh.fetch("reference_revision"), card.provenance.fetch("revision")
      @revisions << { code: card.code, avant: Meka::Exercise.digest(previous), candidat: card.revision,
                      lecon: card.lesson.content_sha256 }
      ref, replacement = [prior_refs, new_refs].map { |rows| rows.find { |r| (r["exercise_id"] || r["reference_id"]) == card.code } }
      compare_case(previous, card.payload, ref, replacement, old.fetch("reference_seed"))
      assert_equal 3, fresh.fetch("versions").size
      assert_equal old.fetch("versions").pluck("seed"), fresh.fetch("versions").pluck("seed")
      old.fetch("versions").zip(fresh.fetch("versions")).each do |a, b|
        assert_equal a.slice("parameters", "bindings"), b.slice("parameters", "bindings")
        compare_case(a.fetch("exercise"), b.fetch("exercise"), a, b, b.fetch("seed"))
      end
    end
  end

  def compare_case(a, b, old, fresh, seed)
    assert_equal a.fetch("code"), b.fetch("code")
    assert_equal a.fetch("interaction"), b.fetch("interaction")
    assert_equal a.dig("correction", "controls"), b.dig("correction", "controls")
    expected = a.dig("correction", "printed", "expected")
    assert_equal expected, b.dig("correction", "printed", "expected")
    assert_equal expected, fresh["expected"] || fresh.dig("proof", "answers")
    assert_equal "juste", MekaV2::Grading.grade(b, expected)[:status]
    if b.fetch("grade") == "CE1" && !b.fetch("code").start_with?("R-CE1-C07-E02")
      assert_equal a.fetch("correction"), b.fetch("correction")
    else
      assert_equal expected, @blind.delete(old.fetch("blind_id"))
    end
    assert_equal b.fetch("grade") == "CE2", old.fetch("blind_id") != fresh.fetch("blind_id")
    @decisions << { code: b.fetch("code"), graine: seed, avant: old.fetch("blind_id"), candidat: fresh.fetch("blind_id"),
                   public_modifie: old.fetch("blind_id") != fresh.fetch("blind_id"), reponses: expected }
  end

  def check_correction(unit, code)
    card = unit.exercises.find_by!(code: code)
    answer = card.payload.dig("correction", "printed", "expected")
    board = card.payload.dig("source", "support")
    case code
    when "R-CE1-C07-E02"
      assert_equal ["Je repère les deux gestes dans le récit.", "Fati porte le sac du petit garçon.",
                    "Elle aide la petite fille à lire.", "Je cherche ce que ces deux gestes ont en commun."],
        card.payload.dig("correction", "steps")
    when "CE2-CT-ENOUGHB"
      assert_equal %w[Enfant Couleur Détail], board.fetch("columns")
      assert_equal "Issa ou Safi", answer.fetch("candidates")
    when "CE2-CT-FACTORA"
      assert_equal ["Essai", "La voile", "La charge"], board.fetch("columns")
      assert_equal 4, board.fetch("rows").size
      assert_equal "Je change seulement la voile pour voir si le bateau met moins de temps pour traverser.", card.payload["steps"].sole["scene"]
      assert_equal ["Comparaison A", "La charge", "Le temps du trajet"], answer.values_at("experiment", "stable", "output")
    when "CM1-CT-REASONA"
      assert_equal "Étape 1", answer.fetch("broken_step")
      text = "Si la première phrase contredit le fait, arrête-toi."
      assert_includes card.lesson.classroom_method, text
      next_step = "Si la première phrase est juste, vérifie la condition de la règle."
      assert_includes card.lesson.classroom_method, next_step
      hints = unit.error_families.filter_map(&:strategy).pluck("hints")
      assert_equal [text, next_step].sort, hints.map(&:last).sort
      refute_includes hints.to_json, "Sinon, vérifie"
    end
  end
end
