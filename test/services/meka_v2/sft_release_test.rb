require "test_helper"
require "tmpdir"

class SftReleaseTest < ActiveSupport::TestCase
  Policy = MekaV2::TrainingPolicy
  Invalid = MekaV2::ReviewEvidence::Invalid

  test "the pinned proposal sets aside 18 independent units and both overlap references" do
    plan = Policy.proposal
    assert_equal 60, plan.fetch("exercises").size
    assert_equal 18, plan.fetch("memory_probe").size
    assert_empty plan.fetch("exercises").keys & plan.fetch("excluded_for_overlap")
    assert_empty plan.fetch("memory_probe").keys & Policy.exclusions.to_a
    assert_equal 55, Policy.exclusions.size
    assert_equal %w[M-CE1-M02-ROUTE1 M-CM2-P08-TERRAIN2], plan.fetch("excluded_for_overlap")
    assert_match(/sonde mémoire/, Policy.exclusion_reason("R-CI-D03", "variante-inédite"))
    assert_match(/six mots/, Policy.exclusion_reason("M-CE1-M02", "M-CE1-M02-ROUTE1"))
    assert_nil Policy.exclusion_reason("M-CE1-M02", "M-CE1-M02-ROUTE2")
    assert_match(/exclu/, Policy.exclusion_reason("R-CP2-F04", "autre"))
    stub_const(Policy, :PROPOSAL_SHA256, "0" * 64) { assert_raises(Invalid) { Policy.proposal } }
  end

  test "signed batch, exact revisions, rollback, no publication and automatic invalidation" do
    assert Rails.env.test?
    assert_equal "meka_v2_test", ApplicationRecord.connection.current_database
    actor = User.create!(name: "Test SFT", email: "sft@example.test", password: "autorisation-test")
    reader = User.create!(name: "Relecture", email: "probe@example.test", password: "relecteur-test", role: "reviewer")
    service = MekaV2::SftRelease.new
    plan = Policy.proposal
    reasons = { actor: actor, authorization: "Accord simulé en test uniquement",
      reason: "Relecture pédagogique du pilote de test", selection_sha256: Policy::PROPOSAL_SHA256 }
    Dir.mktmpdir do |dir|
      path = Pathname(dir).join("release.json")
      stub_const(Policy, :MANIFEST, path) do
        stub_const(Policy, :MANIFEST_SHA256, nil) do
          assert_raises(ArgumentError) { service.prepare!(**reasons, authorization: " ") }
          assert_raises(ArgumentError) { service.prepare!(**reasons, selection_sha256: "ab") }
          assert_raises(ArgumentError) { service.prepare!(**reasons, actor: reader) }
          assert_raises(Invalid) { service.activate!(actor: actor, manifest_sha256: nil) }
          refute path.exist?
          MekaV2::Importer.new.run!
          assert_raises(Invalid) { service.preview }
          consolidation = MekaV2::ReviewConsolidation.new
          consolidation.apply!(actor: actor, expected_sha256: consolidation.preview.fetch(:sha256))
          assert_equal({ "reviewed" => 3294 }, Exercise.group(:status).count)
          check = service.preview
          assert_equal 270, check["konibench_cards"]
          assert_equal 0, check["six_word_hits"]
          assert_equal 8, check["purged_units"]
          assert_equal({ "review" => 21, "memory_recall" => 2 }, check["purged_blocks"])
          assert_equal 1439, check.dig("graph", "relations_kept")
          assert_equal 177, check.dig("graph", "bridges_kept")
          digest = service.prepare!(**reasons)
          assert_equal Digest::SHA256.file(path).hexdigest, digest
          assert_equal 0, Exercise.where(training_allowed: true).count
          assert_equal({ "reviewed" => 3294 }, Exercise.group(:status).count)
          assert_raises(Invalid) { service.activate!(actor: actor, manifest_sha256: digest) }
          raw = path.binread
          document = JSON.parse(raw)
          assert_equal 18, document["reserved_memory_probe_units"].size
          assert_equal plan["exercises"], document["exercises"]
          path.write(JSON.generate(document.merge("reason" => "altéré")))
          stub_const(Policy, :MANIFEST_SHA256, digest) { assert_raises(Invalid) { Policy.release! } }
          stub_const(Policy, :MANIFEST_SHA256, Digest::SHA256.file(path).hexdigest) do
            assert_raises(Invalid) { Policy.release! }
          end
          path.binwrite(raw)
          stub_const(Policy, :MANIFEST_SHA256, digest) do
            # An out-of-date revision must invalidate the batch before the first decision.
            [plan["exercises"].keys.last, plan["memory_probe"].values.first.fetch("exercise_code")].each do |code|
              Exercise.transaction(requires_new: true) do
                stale = Exercise.find_by!(code: code)
                stale.update_column(:revision, "a" * 64)
                assert_raises(Invalid) { service.activate!(actor: actor, manifest_sha256: digest) }
                assert_equal 0, Exercise.where(training_allowed: true).count
                raise ActiveRecord::Rollback
              end
            end
            assert_raises(Invalid) { service.activate!(actor: actor, manifest_sha256: "0" * 64) }
            assert_raises(ArgumentError) { service.activate!(actor: reader, manifest_sha256: digest) }
            # Fail after an actual save to exercise the outer transaction, not just preflight.
            count = 0
            observed = false
            observer = lambda do |*event|
              if event.last[:sql].match?(/UPDATE "exercises" SET/)
                count += 1
                if count == 4
                  observed = true
                  raise Invalid, "arrêt de test"
                end
              end
            end
            ActiveSupport::Notifications.subscribed(observer, "sql.active_record") do
              assert_raises(Invalid) { service.activate!(actor: actor, manifest_sha256: digest) }
            end
            assert observed
            assert_equal({ "reviewed" => 3294 }, Exercise.group(:status).count)
            assert_equal 0, Exercise.where(training_allowed: true).count
            assert_equal check, service.activate!(actor: actor, manifest_sha256: digest)
            assert_equal({ "reviewed" => 3234, "approved" => 60 }, Exercise.group(:status).count)
            assert_equal plan["exercises"], Exercise.where(training_allowed: true).pluck(:code, :revision).to_h
            assert_equal 0, Exercise.where(publication_allowed: true).count
            held = Exercise.joins(:curriculum_unit).where(curriculum_units: { code: plan["memory_probe"].keys })
            assert_equal 108, held.where(status: "reviewed", training_allowed: false).count
            refute Exercise.where(code: plan["excluded_for_overlap"], training_allowed: true).exists?
            assert_equal 3294, MekaV2::PrimaryCatalogue.verify![:exercises]
            assert_raises(Invalid) { service.activate!(actor: actor, manifest_sha256: digest) }
            ex = Exercise.where(training_allowed: true).first
            assert_equal reasons[:reason], ex.review_levels.dig("approved", "reason")
            assert_equal actor.id, ex.review_levels.dig("approved", "actor_id")
            assert Policy.authorized?(ex)
            path.binwrite(raw + " ")
            refute Policy.authorized?(ex)
            path.binwrite(raw)
            ex.update!(tags: ex.tags + ["modifié"])
            assert_equal "draft", ex.reload.status
            refute ex.training_allowed?
            refute ex.review_levels.key?("approved")
            assert_equal 59, Exercise.where(training_allowed: true).count
            assert_equal 3294, MekaV2::PrimaryCatalogue.verify![:exercises]
          end
        end
      end
    end
  end
end
