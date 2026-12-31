require "test_helper"
require "tmpdir"

class Research::RegistryTest < ActiveSupport::TestCase
  Registry = Research::Registry
  Archive = Research::Archive
  Importer = Research::Importer

  def sandbox
    Dir.mktmpdir do |dir|
      @dir = Pathname(dir)
      original = Registry.method(:root)
      Registry.define_singleton_method(:root) { Pathname(dir).join("registry") }
      yield
    ensure
      Registry.define_singleton_method(:root, original)
    end
  end

  def draft
    Registry.save!(ResearchHypothesis.new(code: "H910", title: "Mesure", hypothesis: "Une piste facilite la réussite.",
      baseline: "La voix actuelle.", success_criteria: "Deux réussites supplémentaires."))
  end

  # Opt in with a private bundle so the regular suite never depends on the historical model.
  if ENV["MEKA_V0_ARCHIVE"].present?
    test "the v0 bundle restores twice from a separate export with no duplicate rows" do
      sandbox do
        source = Pathname(ENV.fetch("MEKA_V0_ARCHIVE")).expand_path
        copy = @dir.join("copy")
        [source, copy].each_with_index do |input, index|
          ApplicationRecord.transaction(requires_new: true) do
            assert_empty ResearchHypothesis.all
            2.times { Importer.new(input).run! }
            archive = Research::Verifier.check!
            archive.export!(copy) if index.zero?
            assert_equal copy.join(Archive::INDEX).binread, archive.root.join(Archive::INDEX).binread
            codes = %w[H000 H001]
            expected_run_count = 6
            if source.join("hypotheses/H002/hypothesis.json").file?
              codes << "H002"
              draft = ResearchHypothesis.find_by!(code: "H002")
              assert_equal "draft", draft.status
              assert_empty draft.runs
              assert_equal 30, Registry.plan_for(draft).fetch("items").size
            end
            if source.join("hypotheses/H003/hypothesis.json").file?
              codes << "H003"
              paired = ResearchHypothesis.find_by!(code: "H003")
              assert_equal "draft", paired.status
              assert_empty paired.runs
              plan = Registry.plan_for(paired)
              assert_equal plan.dig("authorization", "budget_micro_usd"), paired.budget_micro_usd
              assert_equal plan.dig("authorization", "colab_units"), paired.colab_budget
              assert_equal %w[sol luna], plan.fetch("simulators")
              assert_equal %w[astra sol], plan.fetch("judges")
              assert_equal 9, plan.dig("calibration", "conversation_ids").uniq.size
              items = plan.fetch("items")
              assert_equal 20, items.pluck("unit_code").uniq.size
              assert_equal({ "chat" => 15, "app" => 3, "app_memory" => 2 }, items.pluck("mode").tally)
              assert_equal({ "train" => 18, "validation" => 2 }, items.pluck("split").tally)
              assert_equal 40, items.flat_map { |item| item.fetch("dialogue_ids").values }.uniq.size
              assert_equal plan.fetch("source_sha256"), archive.hashes.fetch(plan.fetch("source"))
              assert items.all? { |item| item.key?("initial_answer") == (item["mode"] == "chat") }
            end
            if source.join("hypotheses/H004/hypothesis.json").file?
              codes << "H004"
              study = ResearchHypothesis.find_by!(code: "H004")
              replay = Registry.plan_for(study)
              authorized = replay.fetch("status") == "authorized"
              budget = authorized ? 1_600_000 : 0
              assert_equal [budget, 0], [study.budget_micro_usd, study.colab_budget]
              assert_equal({ "paid_api" => authorized, "budget_micro_usd" => budget, "colab_units" => 0, "training" => false },
                replay.fetch("authorization"))
              if authorized
                expected_run_count += 1
                run = study.runs.sole
                assert_equal ["RUN-H004-01", "diagnostic"], [run.code, run.kind]
                assert_empty run.conversations
                if source.join("hypotheses/H004/findings.md").file?
                  assert_equal %w[completed inconclusive completed], [study.status, study.verdict, run.status]
                  assert_equal archive.hashes.fetch("hypotheses/H004/plan.json"), run.config.fetch("plan_sha256")
                  assert_equal [181, 1_089_043, 0], [run.results.fetch("calls"), run.cost_micro_usd, run.colab_units]
                  assert_equal run.cost_micro_usd, run.results.fetch("cost_by_track_micro_usd").values.sum
                  assert_nil run.results.fetch("human_arbitration").fetch("cost_per_useful_dialogue_micro_usd")
                  assert_equal false, run.config.fetch("training_allowed")
                else
                  assert_equal %w[running running], [study.status, run.status]
                end
              else
                assert_equal "draft", study.status
                assert_empty study.runs
              end
              reference = "hypotheses/H003/plan.json"
              assert_equal archive.hashes.fetch(reference), replay.dig("checksums", "experiments/#{reference}")
              rows = replay.fetch("items")
              assert_equal items.pluck("id", "revision"), rows.pluck("source_item_id", "revision")
              assert_equal 15, rows.count { |row| row.key?("shared_prefix_sha256") }
              assert_equal 5, rows.count { |row| row.key?("initial_event") }
              groups = replay.fetch("A").values_at("calibration_pilots", "internal_check_pilots")
              assert_equal [12, 8], groups.map(&:size)
              assert_equal rows.pluck("pilot_id").sort, groups.flatten.sort
            end
            assert_equal codes, ResearchHypothesis.order(:code).pluck(:code)
            assert_equal expected_run_count, ResearchRun.count
            assert_equal({ "admitted" => 363, "rejected" => 5 }, SftConversation.group(:status).count)
            assert_equal({ "train" => 156, "validation" => 22 }, SftDatasetItem.group(:split).count)
            assert_equal 0, SftDatasetItem.where.not(message_override: nil).count
            assert_equal({ "single_turn" => 77, "A" => 18, "B" => 60, "decision_support" => 23 },
              SftDatasetItem.with_history_format.map(&:history_format).tally)
            assert_equal 95, SftDatasetItem.where(format: "A").count
            dataset = SftDataset.sole
            assert_equal dataset, ResearchRun.find_by!(code: "RUN-003").dataset
            assert_equal 3, ResearchRun.where(source_model_run: ResearchRun.find_by!(code: "RUN-003")).count
            assert_equal({ "with_memory" => 4, "without_memory" => 1, "consecutive" => 0 },
              dataset.coverage_summary.dig("partial_guidance", "train"))
            assert_not dataset.authorized_for_training?
            raise ActiveRecord::Rollback
          end
          Registry.root.rename(@dir.join("original")) if index.zero?
        end
      end
    end
  end

  def result_package
    folder = @dir.join("return")
    path = "hypotheses/H910/runs/R910/manifest.json"
    data = JSON.parse(Registry.root.join(path).read)
    archive = Archive.new(folder)
    archive.transaction { archive.write(path, data.merge("status" => "completed", "results" => { "success" => 2 }).to_json) }
    folder
  end

  test "first run locks the criteria, accepts one result and archives the conclusion" do
    sandbox do
      hypothesis = draft
      Registry.start!(hypothesis_code: hypothesis.code, code: "R910", title: "Essai", kind: "diagnostic")
      assert hypothesis.reload.protocol_locked?
      assert_not hypothesis.update(success_criteria: "Autre critère")
      assert_not hypothesis.reload.update(status: "completed", verdict: "supported", decision: "A", findings: "B")
      package = result_package
      2.times { Importer.new(package).run! }
      assert_equal 2, hypothesis.runs.sole.results["success"]
      hypothesis.reload.assign_attributes(status: "completed", verdict: "supported", decision: "A", findings: "B")
      Registry.save!(hypothesis)
      assert_not hypothesis.update(findings: "Nouvelle conclusion")
      assert Registry.root.join("hypotheses/H910/findings.md").file?
      assert Research::Verifier.check!
      assert_raises(ActiveRecord::RecordNotSaved) do
        Registry.start!(hypothesis_code: "H910", code: "R911", kind: "diagnostic", title: "Tardif")
      end
    end
  end

  test "a failed transaction restores both the original archive and the database" do
    sandbox do
      original = draft
      index = Registry.root.join("SHA256SUMS").binread
      previous = Registry.root.join("hypotheses/H910/runs")
      previous.mkpath
      assert_raises(Archive::Error) do
        archive = Archive.new(Registry.root)
        archive.transaction do
          original.update!(title: "Erreur")
          archive.write("hypotheses/H910/hypothesis.json", "{}")
          archive.write("hypotheses/H910/runs/R912/a/trace.json", "{}")
          archive.write("hypotheses/H910/../../outside.json", "interdit")
        end
      end
      assert_equal "Mesure", original.reload.title
      assert_equal index, Registry.root.join("SHA256SUMS").binread
      assert previous.directory?
      assert previous.empty?
      archive = Archive.new(Registry.root)
      archive.transaction do
        archive.write("hypotheses/H910/runs/R913/manifest.json", "{}")
        raise ActiveRecord::Rollback
      end
      assert previous.empty?
      assert Research::Verifier.check!
    end
  end

  test "an export is portable, checks every byte and never overwrites a changed protocol" do
    sandbox do
      record = draft
      copy = Archive.new(Registry.root).export!(@dir.join("export"))
      record.update!(title: "Évolution locale")
      assert_raises(Archive::Error) { Importer.new(copy.root).run! }
      copy.root.join("hypotheses/H910/README.md").write("Modification")
      assert_raises(Archive::Error) { Importer.new(copy.root).run! }
      assert_equal "Évolution locale", record.reload.title
    end
  end

  test "a revoked dataset or a draft cannot be used to start training" do
    sandbox do
      hypothesis = draft
      lot = SftDataset.create!(code: "draft", name: "Lot", manifest_path: "datasets/draft/manifest.json", manifest_sha256: "a" * 64)
      assert_raises(Archive::Error) do
        Registry.start!(hypothesis_code: hypothesis.code, code: "R911", kind: "training", title: "Essai", dataset_code: lot.code)
      end
      assert_not hypothesis.reload.protocol_locked?
      assert_empty hypothesis.runs
    end
  end

  test "freezing a new dataset preserves the source and writes the same version on disk" do
    sandbox do
      hypothesis = draft
      run = Registry.start!(hypothesis_code: hypothesis.code, code: "R914", kind: "distillation", title: "Exemple")
      messages = %w[system user assistant].map { |role| { "role" => role, "content" => "Texte" } }
      source = run.conversations.create!(code: "C1", messages: messages, turn_count: 1, exercise_code: "C",
        exercise_revision: "b" * 64, content_sha256: "d" * 64, grade: "CI", subject: "lecture", mode: "chat", status: "admitted")
      path = "datasets/EX/manifest.json"
      archive = Archive.new(Registry.root)
      archive.transaction { archive.write(path, { code: "EX", status: "draft" }.to_json) }
      dataset = SftDataset.create!(code: "EX", name: "Essai", manifest_path: path, manifest_sha256: archive.hashes[path])
      item = dataset.items.create!(conversation: source, code: "I1", split: "train", item_kind: "voice", format: "B",
        messages: messages, turn_count: 1, token_count: 10, assistant_token_count: 2, content_sha256: "e" * 64, trajectory: "non renseigné")
      assert_nil item.reload.message_override
      assert_equal messages, item.messages
      frozen = Registry.freeze_dataset!("EX")
      assert frozen.readonly?
      assert_equal "frozen", JSON.parse(Registry.root.join(path).read)["status"]
      assert_equal frozen.manifest_sha256, archive.verify!.hashes[path]
      assert_equal 1, frozen.coverage_summary.dig("totals", "train", "items")
      assert_raises(ActiveRecord::ReadOnlyRecord) { frozen.update!(name: "Modification") }
      assert_not item.dup.tap { |copy| copy.code = "I2" }.valid?
    end
  end
end
