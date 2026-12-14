module SyncBundle
  VERSION = 2

  # Only these research fields travel between databases. Associations travel by code.
  FIELDS = {
    "curriculum_unit_versions" => %w[version_number title course exercises assessment source_paths content_sha256 status],
    "exercises" => %w[code internal_ref family sub_notion title split scene_key prompt_text expected_answer pedagogical_intent available_tools validation_status validation_passes_count current_version_number metadata],
    "exercise_versions" => %w[version_number prompt_text expected_answer scene_key change_summary validator_label verdict is_final reviewed_at],
    "simulated_dialogues" => %w[code family sub_notion pair_id pair_type simulated_error_summary initial_prompt available_tools generator_model child_model validator_model teacher_isolation_verified deterministic_verdict deterministic_details ai_review_verdict ai_review_summary ai_review_details final_status ready_for_sft outcome_summary turns attempts_count metadata],
    "datasets" => %w[code name description status train_count val_count train_sha256 val_sha256 source_breakdown manifest_path metadata frozen_at],
    "training_examples" => %w[code split sub_notion family coach_role phase provenance user_prompt target_constat_geste target_obstacle target_outil target_message_enfant target_action_attendue target_prochaine_etape target_raw review_status metadata],
    "training_runs" => %w[code experiment_group title base_model quantization gpu_type status epochs_completed best_epoch best_checkpoint final_train_loss best_eval_loss duration_seconds stop_reason reload_verified hyperparameters epoch_metrics adapter_sha256 artifact_location guardrail_version notes started_at completed_at],
    "model_versions" => %w[code name architecture size_label quantized_ram_gb status strict_pass_rate strict_passed strict_total pairs_passed pairs_total geste_score false_touch_rate elo_like_score decision_rationale decision_made_at metrics_summary artifact_uri],
    "predictions" => %w[benchmark_name case_code sub_notion prompt_snapshot constat_geste obstacle outil message_enfant action_attendue prochaine_etape raw_output auto_checks passed_strict latency_ms tokens_generated],
    "blind_duels" => %w[code title description benchmark_name evaluator_type status summary_stats conclusion conducted_at],
    "blind_duel_items" => %w[case_code sub_notion scene_key prompt_text child_gesture_summary available_tools candidate_payloads ai_scores ai_preference ai_notes position]
  }.freeze

  REFERENCES = {
    "exercise_versions" => %w[exercise_code],
    "simulated_dialogues" => %w[exercise_code],
    "datasets" => %w[source_teacher_review_ids examples_complete],
    "training_examples" => %w[dataset_code exercise_code simulated_dialogue_code parent_example_code parent_dataset_code],
    "training_runs" => %w[dataset_code],
    "model_versions" => %w[training_run_code dataset_code],
    "predictions" => %w[model_code exercise_code],
    "blind_duels" => %w[model_codes],
    "blind_duel_items" => %w[blind_duel_code exercise_code sealed_mapping]
  }.freeze

  def self.notion!(identifiers)
    raw_code = identifiers.fetch("notion_code", "M01")
    codes = [ raw_code ]
    if raw_code.match?(/\AN(0[1-9]|1\d|2[0-2])\z/) && [ nil, "", "maths" ].include?(identifiers["subject_code"])
      codes << raw_code.sub(/\AN/, "M")
    end
    scope = Notion.joins(chapter: %i[grade_level subject]).where(code: codes.uniq)
    scope = scope.where(grade_levels: { code: identifiers["grade_code"] }) if identifiers.key?("grade_code")
    scope = scope.where(subjects: { code: identifiers["subject_code"] }) if identifiers.key?("subject_code")
    scope = scope.where(chapters: { code: identifiers["chapter_code"] }) if identifiers.key?("chapter_code")
    scope.sole
  end
end
