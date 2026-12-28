module Konibench
  class RunImporter
    def initialize(dir:, code:, name:, scope:, launched_by_email: nil)
      @dir, @code, @name, @scope = dir, code.to_s.strip, name.to_s.strip, scope
      @email = launched_by_email.presence
    end

    def run!
      raise ArgumentError, "Code ou nom de campagne absent" if @code.blank? || @name.blank?
      launcher = User.find_by!(email: @email) if @email
      @export = RunExport.new(dir: @dir, scope: @scope)
      # Prepare all mappings, including the last rating, before the first INSERT.
      rows = @export.entries.map do |entry|
        [entry, execution_fields(entry), entry.generation.fetch("turns").map { |t| turn_fields(t, entry.generation["mode"]) },
          entry.ratings.map { |key, (rating, score)| [key, judgment_fields(key, rating), score] }]
      end

      Run.transaction do
        run = Run.lock.find_or_initialize_by(code: @code)
        if run.persisted? && (run.scope != @scope || run.status == "published" || run.trace_quality != "complete")
          raise ArgumentError, "Campagne incompatible ou déjà publiée"
        end
        existing = run.executions.lock.preload(:execution_turns, judgments: :judgment_checks)
          .index_by { |ex| [ex.scenario_id, ex.tutor_model_id, ex.mode] }
        unless (existing.keys - @export.entries.map(&:identity)).empty?
          raise ArgumentError, "Dossier incomplet pour cette campagne. Importer le dossier fusionné du runner."
        end
        codes = blind_codes(existing)
        gate = @export.gate
        ended = [@export.started_at, run.finished_at, *@export.failures.map { |f| Time.iso8601(f.fetch("failed_at")) },
          *rows.flat_map { |_, _, _, ratings| ratings.map { |_, fields, _| fields[:judged_at] } }].compact.max
        run.update!(name: @name, scope: @scope, launched_by: launcher || run.launched_by,
          runner_version: gate.fetch("runner_version"), tutor_prompt_version: "kb2_p8_call_v3",
          judge_prompt_version: gate.fetch("prompt_version"), primary_judge_model: judge_model("astra"),
          simulator_model: @export.simulator, simulator_config: simulator_config,
          trace_quality: "complete", traps_gate_passed: true,
          traps_gate_results: gate.merge("judge_failures" => @export.failures),
          status: "completed", started_at: [run.started_at, @export.started_at].compact.min, finished_at: ended)

        @export.banks.each_with_index do |bank, i|
          run.run_banks.find_or_initialize_by(bank: bank).update!(position: i + 1)
        end
        rows.each do |entry, fields, turns, ratings|
          ex = existing[entry.identity] || run.executions.build(scenario: entry.scenario, tutor_model: entry.tutor,
            mode: entry.generation["mode"], blind_code: codes.fetch(entry.identity))
          replace = ex.persisted? && ex.transcript_text != fields[:transcript_text]
          ex.update!(fields)
          sync_turns(ex, turns)
          sync_judgments(ex, ratings, entry.errors, replace)
        end
        tutor_cost = @export.entries.sum { |e| e.generation["cost_micro_usd"] + e.generation.fetch("sim_cost_micro_usd", 0) }
        judge_cost = Judgment.joins(:execution).where(konibench_executions: { run_id: run.id }).sum(:cost_micro_usd)
        run.update!(total_cost_micro_usd: tutor_cost + judge_cost + @export.gate_cost)
        run
      end
    end

    private

    def judge_model(key) = @export.models.fetch(RunExport::JUDGES.fetch(key))

    def simulator_config
      config = @export.entries.filter_map { |e| e.generation["simulator"] }.first
      config ? config.slice("backend", "model") : {}
    end

    # Stable under file reordering. Later additions cannot renumber a reviewed response.
    def blind_codes(existing)
      key = Rails.application.key_generator.generate_key("konibench/blind/v1")
      index = existing.values.map { |ex| ex.blind_code.delete_prefix("EVAL-").to_i }.max || 0
      fresh = @export.entries.reject { |entry| existing.key?(entry.identity) }
      fresh.sort_by! do |entry|
        parts = [@code, entry.scenario.scenario_code, entry.tutor.code, entry.generation["mode"]]
        OpenSSL::HMAC.hexdigest("SHA256", key, parts.to_json)
      end
      fresh.to_h { |entry| [entry.identity, format("EVAL-%03d", index += 1)] }
    end

    def usage(row, key = "usage")
      data = row.fetch(key)
      details = data["completion_tokens_details"] || data["output_tokens_details"] || {}
      { cost_micro_usd: row.fetch("cost_micro_usd"),
        prompt_tokens: data["prompt_tokens"] || data["input_tokens"],
        completion_tokens: data["completion_tokens"] || data["output_tokens"],
        reasoning_tokens: data["reasoning_tokens"] || details["reasoning_tokens"] }
    end

    def millis(row) = (row.fetch("latency_s") * 1000).round

    def execution_fields(entry)
      row = entry.generation
      det = row.fetch("det")
      reasoning = row["effective_reasoning"]
      effort = reasoning.is_a?(Hash) ? reasoning["effort"] || reasoning["enabled"] : reasoning
      flags = det.merge(row.slice("error_message", "simulator", "sim_cost_micro_usd", "finish_reasons"),
        "judge_errors" => entry.errors)
      usage(row, "usage_summary").merge(status: row.fetch("status"), trace_quality: "complete",
        turns_count: row["turns"].size, final_reached: row["final_reached"],
        demonstration_reached: row["demonstration_reached"], total_latency_ms: millis(row),
        transcript_text: row.fetch("response_text"), tutor_only_text: row.fetch("tutor_only_text"),
        effective_max_tokens: row["effective_max_tokens"], effective_reasoning: effort&.to_s,
        reasoning_downgraded: row["reasoning_downgraded"], det_flags: flags,
        det_word_count: det["words"], det_tts_clean: det["tts_clean"], det_g3_pass: det["g3_det_pass"],
        det_over_budget: det["over_budget"])
    end

    def turn_fields(turn, mode)
      request = turn.fetch("tutor_request_payload")
      metrics = turn.slice("words", "within_budget", "budget_words", "turn_meta", "effective_max_tokens",
        "effective_reasoning", "reasoning_downgraded", "sim_cost_micro_usd", "mode_attendu_app",
        "numero_erreur_app", "approches_deja_essayees_app")
      usage(turn).merge(turn_index: turn["tour"], phase: turn["phase"], trace_quality: "complete",
        student_input_text: turn.fetch("eleve"), student_verdict_before: turn.fetch("student_verdict_before"),
        tutor_output_text: turn.fetch("tuteur"), app_context_sent: mode == "app" ? app_context(request) : nil,
        tutor_request_payload: request, tutor_raw_response: turn.fetch("tutor_raw_response"),
        finish_reason: turn.fetch("finish_reason"), latency_ms: millis(turn),
        cached: turn.fetch("cached"), provider_cache_key: turn["cache_key"], det_turn_metrics: metrics,
        sim_request_payload: turn["sim_request_payload"], sim_raw_response: turn["sim_raw_response"],
        sim_state_after: turn["sim_meta"])
    end

    def app_context(request)
      text = request.fetch("messages").find { |m| m["role"] == "user" }.fetch("content")
      json = text[/^\{.*^\}/m]
      JSON.parse(json).fetch("contexte_app") if json
    end

    def judgment_fields(key, row)
      primary = key == "astra"
      usage(row).merge(evaluator_kind: primary ? "ai_primary" : "ai_audit", evaluator_key: key,
        judge_model: judge_model(key), judge_prompt_version: row.fetch("prompt_version"),
        judge_request_payload: row.fetch("judge_request_payload"), judge_raw_response: row.fetch("judge_raw_response"),
        finish_reason: row.fetch("finish_reason"), trace_quality: "complete", is_official: primary,
        justification: row.fetch("justification"), latency_ms: millis(row), tts_clean: row.fetch("tts_clean"),
        judged_at: Time.iso8601(row.fetch("judged_at")))
    end

    def sync_turns(ex, rows)
      old = ex.execution_turns.index_by(&:turn_index)
      rows.each do |attrs|
        turn = old.delete(attrs[:turn_index]) || ex.execution_turns.build
        turn.update!(attrs)
      end
      old.each_value(&:destroy!)
    end

    def sync_judgments(ex, ratings, errors, replace)
      previous = ex.judgments.index_by(&:evaluator_key)
      previous.delete_if do |key, judgment|
        discard = replace || ex.status != "completed" || errors.key?(key)
        if discard
          JudgmentCheck.where(judgment_id: judgment.id).delete_all
          judgment.destroy!
        end
        discard
      end
      ratings.each do |key, fields, score|
        score.save!(previous[key] || ex.judgments.build, fields)
      end
    end
  end
end
