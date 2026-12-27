require "test_helper"
require "tmpdir"

class Meka01EvidenceTest < ActiveSupport::TestCase
  test "seul le checkpoint finalement retenu marque la courbe" do
    metrics = Meka01Importer.new.send(:build_epoch_metrics, {
      "meilleure_epoque" => 3,
      "pertes_par_epoque" => [ 1, 2, 3, 4 ].map { |e| { "epoque" => e, "nouveau_minimum" => e <= 3 } }
    })
    assert_equal [ 3 ], metrics.select { |m| m.fetch("is_best") }.pluck("epoch")
  end

  test "le score strict et les préférences additionnent uniquement les deux lots de l’ablation" do
    Dir.mktmpdir do |root|
      dir = Pathname.new(root).join(Meka01Importer::ABLATION_DIR)
      dir.mkpath
      [
        [ "res3", 15, 17, 5, 6, { "LORA_V4_E4B" => 15, "BASE_E4B" => 4, "aucune" => 1 } ],
        [ "duel2", 20, 11, 8, 2, { "LORA_V4_E4B" => 19, "egalite" => 1 } ]
      ].each do |lot, lora, base, l_pairs, b_pairs, preferences|
        models = { "LORA_V4_E4B" => [ lora, l_pairs ], "BASE_E4B" => [ base, b_pairs ] }
        models.transform_values! do |wins, pairs|
          { "total_reussis_20" => wins, "paires_reussies_8" => pairs, "criteres_20" => { "geste" => 20 } }
        end
        dir.join("depouillement_#{lot}.json").write({ modeles: models, preferences: { tous_20: preferences } }.to_json)
      end
      summary = Meka01Importer.new(source_root: root).send(:ablation_summary)
      assert_equal 35, summary.dig("combine_40", "LORA_V4_E4B", "total_reussis_40")
      assert_equal 28, summary.dig("combine_40", "BASE_E4B", "total_reussis_40")
      assert_equal 8, summary.dig("combine_40", "BASE_E4B", "paires_reussies_16")
      assert_equal({ "LORA_V4_E4B" => 34, "BASE_E4B" => 4, "egalite" => 1, "aucune" => 1 }, summary.fetch("preferences_40"))
      assert_equal 2, summary.fetch("sources").size
    end
  end

  test "un exemple de validation garde son outil et sa provenance à chaque import" do
    notion = make_notion
    dataset = DatasetVersion.create!(code: "EVIDENCE-V5", name: "V5", notion: notion, val_count: 1)
    Dir.mktmpdir do |root|
      path = Pathname.new(root).join("validation.jsonl")
      target = { "outil_choisi" => "afficher_aplomb_support", "message_enfant" => "Regarde les deux traits." }
      path.write({ exemple_id: "EX-1", cible_structuree: target, categorie_v3: "aplomb" }.to_json)
      importer = Meka01Importer.new(source_root: root)
      importer.instance_variable_set(:@n01, notion)
      2.times { importer.send(:import_jsonl_examples!, dataset, path, "val") }
      example = dataset.training_examples.val_split.sole
      assert_equal "afficher_aplomb_support", example.target_outil
      assert_equal "targeted_v3", example.provenance
      assert_equal "validation.jsonl", example.metadata.fetch("source_file")
      assert_empty dataset.training_examples.train_split
    end
  end

  test "la reprise des anciennes copies conserve les identifiants et les versions rédigées ensuite" do
    importer = Meka01Importer.new
    notion = make_notion
    importer.instance_variable_set(:@n01, notion)
    row = { "id" => "E01", "consigne" => "Touche la banane.", "titre" => "Banane", "sceneId" => "ENT_01a" }
    meta = { "source" => Meka01Importer::STUDENT_SOURCE, "source_version" => "1.0" }
    exercise = notion.exercises.create!(code: "E01", title: "Banane", prompt_text: row["consigne"], scene_key: "ENT_01a",
      metadata: meta.slice("source"), current_version_number: 2, validation_status: "validated", validation_passes_count: 2)
    draft = exercise.exercise_versions.create!(version_number: 1, prompt_text: row["consigne"], scene_key: "ENT_01a",
      change_summary: Meka01Importer::LEGACY_DRAFT_SUMMARY, validator_label: "V4 Pro · Contrôle initial")
    published = exercise.exercise_versions.create!(version_number: 2, prompt_text: row["consigne"], scene_key: "ENT_01a",
      change_summary: Meka01Importer::LEGACY_FINAL_SUMMARY, validator_label: "Revue interne + V4 Pro", is_final: true)
    2.times { importer.send(:upsert_student_exercise!, row, "train", meta) }
    assert_equal "pending", exercise.reload.validation_status
    assert_equal 0, exercise.validation_passes_count
    assert_equal "documented", published.reload.verdict
    assert_nil published.reviewed_at
    assert_equal "legacy_copy", draft.reload.verdict
    assert_equal 2, exercise.exercise_versions.count
    exercise.exercise_versions.create!(version_number: 3, prompt_text: "Reformulation de l’enseignant.")
    exercise.update!(current_version_number: 3, prompt_text: "Reformulation de l’enseignant.")
    importer.send(:upsert_student_exercise!, row, "train", meta)
    assert_equal "Reformulation de l’enseignant.", exercise.reload.prompt_text
  end

  test "un bilan agrégé divergent annule la réconciliation des bulletins" do
    passed = { "geste" => true, "realisable" => true, "cherche" => true, "bloquants" => [] }
    failed = passed.merge("bloquants" => [ "contradiction_scene" ])
    ballots = 40.times.to_h do |i|
      vote = i < 38 ? "modèle 1" : %w[aucune egalite][i - 38]
      [ i, { pair: ("paire-#{i / 2}" if i < 32), preference: vote, scores: { "modèle 1" => passed, "modèle 2" => failed } } ]
    end
    summary = { "combine_40" => {
      "modèle 1" => { "total_reussis_40" => 40, "paires_reussies_16" => 16, "geste_40" => 40 },
      "modèle 2" => { "total_reussis_40" => 0, "paires_reussies_16" => 0, "geste_40" => 40 }
    }, "preferences_40" => { "modèle 1" => 38, "aucune" => 1, "egalite" => 1 } }
    reconcile = -> { Meka01Importer.new.send(:reconcile_duel!, "DUEL", summary, ballots) }
    assert reconcile.call
    summary.fetch("combine_40").fetch("modèle 2")["total_reussis_40"] = 1
    assert_match(/total_reussis_40 divergent/, assert_raises(RuntimeError) { reconcile.call }.message)
    summary.fetch("combine_40").fetch("modèle 2")["total_reussis_40"] = 0
    summary["preferences_40"] = { "modèle 1" => 38, "egalite" => 2 }
    assert_match(/préférences/, assert_raises(RuntimeError) { reconcile.call }.message)
  end

  test "a legacy teacher duel recovers evidence only for the identical response and model" do
    notion = make_notion
    importer = Meka01Importer.new
    importer.instance_variable_set(:@n01, notion)
    source = notion.blind_duels.create!(code: "DUEL-EXP09-4WAY-40", title: "Source", status: "completed")
    target = notion.blind_duels.create!(code: "DUEL-TEACHER-N01-AB", title: "En cours", status: "open")
    fields = { case_code: "RES3-04-A", prompt_text: "Consigne", child_gesture_summary: "Contact" }
    same = { "outil" => "afficher_aplomb_support", "message_enfant" => "Observe les traits." }
    source.blind_duel_items.create!(**fields, candidate_payloads: { "C1" => same.merge("executable_auto" => true), "C2" => same.merge("executable_auto" => false) },
      sealed_mapping: { "C1" => 20, "C2" => 10 })
    item = target.blind_duel_items.create!(**fields, candidate_payloads: { "A" => same, "B" => same.merge("message_enfant" => "Texte retouché.") },
      sealed_mapping: { "A" => 10, "B" => 20 })
    2.times { importer.send(:refresh_teacher_tool_evidence!) }
    assert_equal same.merge("executable_auto" => false), item.reload.candidate_payloads["A"]
    assert_equal same.merge("message_enfant" => "Texte retouché."), item.candidate_payloads["B"]
    assert_equal({ "A" => 10, "B" => 20 }, item.sealed_mapping)
  end

  private

  def make_notion
    grade = GradeLevel.create!(code: "EVIDENCE-CI", name: "CI")
    subject = Subject.create!(code: "evidence-math", name: "Maths")
    chapter = Chapter.create!(code: "EVIDENCE-1", name: "CI", grade_level: grade, subject: subject)
    Notion.create!(code: "EVIDENCE-N01", name: "Espace", chapter: chapter)
  end
end
