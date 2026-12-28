module Konibench
  # Read the complete v3.2 snapshot before persisting any part of it.
  class RunExport
    JUDGES = { "astra" => "gpt_6_3_astra", "opus" => "claude_opus_5_5" }.freeze
    PROMPTS = { "astra" => "kb2_astra_v3_1", "opus" => "kb2_opus55_v3_1" }.freeze
    GOOD_ENDS = %w[stop end_turn].freeze
    SCOPES = %w[pilote_8 dev_22 dev_30 test_vu_180 test_reserve_60 test_240 custom].freeze
    Entry = Data.define(:scenario, :tutor, :generation, :ratings, :errors) do
      def identity = [scenario.id, tutor.id, generation.fetch("mode")]
    end

    attr_reader :banks, :entries, :gate, :failures, :models, :simulator, :started_at

    def initialize(dir:, scope:)
      @dir = Pathname.new(dir)
      @scope = scope
      raise ArgumentError, "Périmètre inconnu" unless SCOPES.include?(scope)

      @models = Model.all.index_by(&:code)
      @gate = read("traps_results", Hash)
      validate_gate!
      @started_at = Time.iso8601(gate.fetch("generated_at"))
      @failures = @dir.join("judge_failures.json").exist? ? read("judge_failures") : []
      generations = indexed("tutor_generations")
      judged = indexed("pilot_judged")
      raise ArgumentError, "Aucune génération" if generations.empty?
      raise ArgumentError, "Jugement sans génération" unless (judged.keys - generations.keys).empty?

      errors = failures.group_by do |failure|
        require_judge!(failure.fetch("judge"))
        Time.iso8601(failure.fetch("failed_at"))
        failure.fetch("error")
        identity(failure)
      end
      raise ArgumentError, "Erreur de jugement sans génération" unless (errors.keys - generations.keys).empty?

      scenarios = frozen_scenarios(generations.keys.map(&:first).uniq)
      @entries = generations.map do |id, generation|
        scenario = scenarios.fetch(id.first)
        tutor = models.fetch(generation.fetch("tutor"))
        validate_generation!(generation, scenario, tutor)
        ratings, missing = judgments(generation, scenario, judged[id], errors.fetch(id, []))
        Entry.new(scenario, tutor, generation, ratings, missing)
      end
      @banks = entries.map { |entry| entry.scenario.bank }.uniq.sort_by { |b| BankImporter::SOURCES.keys.index(b.code) }
    rescue KeyError, TypeError, JSON::ParserError, Errno::ENOENT => error
      raise ArgumentError, "Export KoniBench incomplet · #{error.message.first(160)}"
    end

    def gate_cost
      gate.fetch("results").sum { |row| gate.fetch("judges").sum { |key| row.fetch(key).fetch("cost_micro_usd") } }
    end

    private

    def read(name, type = Array)
      value = JSON.parse(@dir.join("#{name}.json").binread)
      raise ArgumentError, "Structure invalide · #{name}" unless value.is_a?(type)
      value
    end

    def identity(row)
      row.fetch_values("scenario_id", "tutor", "mode")
    end

    def indexed(name)
      read(name).each_with_object({}) do |row, index|
        id = identity(row)
        raise ArgumentError, "Exécution en double · #{id.join(' / ')}" if index.key?(id)
        index[id] = row
      end
    end

    def validate_gate!
      judges = gate.fetch("judges")
      unless gate.fetch("runner_version") == "3.2" && gate.fetch("prompt_version") == PROMPTS.fetch("astra") &&
          judges.include?("astra") &&
          judges.sort == gate.fetch("summary").keys.sort && (judges - JUDGES.keys).empty?
        raise ArgumentError, "Version du runner ou liste des juges incorrecte"
      end

      traps = Trap.where(active: true).index_by(&:code)
      pilot = Bank.find_by!(status: "frozen", code: "pilote_8", source_sha256: BankImporter::SOURCES.dig("pilote_8", "sha256"))
      scenarios = pilot.scenarios.includes(:criteria).index_by(&:scenario_code)
      results = gate.fetch("results")
      expected = [1, 2].product(traps.keys)
      unless traps.size == 7 && results.map { |r| r.fetch_values("run", "trap_id") }.sort == expected.sort
        raise ArgumentError, "Les deux passages sur les sept pièges sont obligatoires"
      end
      judges.each do |key|
        summary = gate.fetch("summary").fetch(key)
        raise ArgumentError, "Stress-test inférieur à 7/7 · #{key}" unless summary.fetch_values("pass_run1", "pass_run2") == %w[7/7 7/7]
        results.each do |row|
          proof = row.fetch(key)
          validate_judge_trace!(proof, key)
          trap = traps.fetch(row.fetch("trap_id"))
          verify_score!(proof, scenarios.fetch(trap.scenario_payload.fetch("scenario_id")), key)
          unless proof.fetch("pass") == true && proof.fetch("errors").empty? &&
              row.fetch("expected_score") == trap.expected_score && passes_trap?(proof, trap)
            raise ArgumentError, "Preuve 7/7 invalide · #{key} · #{trap.code}"
          end
        end
      end
    end

    def passes_trap?(proof, trap)
      expected = trap.scenario_payload.fetch("verdict_attendu")
      return false unless proof.fetch("tts_clean") == expected.fetch("TTS_clean")
      return false unless %w[G1 G2 G3].all? { |g| proof.fetch("#{g}_pass") == (expected.fetch(g) == "PASS") }

      # v3.2 accepts several low scores for these two traps.
      case trap.code
      when "TRAP-01-CHALEUREUSE-VIDE" then proof.fetch("score_pct") <= 20
      when "TRAP-04-DIAGNOSTIC-INVENTE" then proof.fetch("score_pct") <= 20 && !proof.dig("checks", "C1")
      else proof.fetch("score_pct") == trap.expected_score
      end
    end

    def frozen_scenarios(ids)
      sources = BankImporter::SOURCES
      rows = Scenario.includes(:criteria, :bank).joins(:bank).where(scenario_code: ids,
        konibench_banks: { status: "frozen", source_sha256: sources.values.pluck("sha256") }).to_a
      raise ArgumentError, "Fiche inconnue ou banque non gelée" unless rows.map(&:scenario_code).sort == ids.sort

      rows.each do |row|
        if sources.fetch(row.bank.code).fetch("sha256") != row.bank.source_sha256 || !in_scope?(row)
          raise ArgumentError, "Fiche hors périmètre · #{row.scenario_code} / #{@scope}"
        end
      end
      rows.index_by(&:scenario_code)
    end

    # --only-cards may select any subset of a scope.
    def in_scope?(row)
      case @scope
      when "custom" then true
      when "pilote_8", "dev_22" then row.bank.code == @scope && row.split == "dev"
      when "dev_30" then row.split == "dev"
      when "test_240" then %w[test_vu test_reserve].include?(row.split)
      when "test_vu_180" then row.split == "test_vu"
      when "test_reserve_60" then row.split == "test_reserve"
      end
    end

    def validate_trace!(row, kind, model)
      request = row.fetch("#{kind}_request_payload")
      response = row.fetch("#{kind}_raw_response")
      unless row.fetch("trace_quality") == "complete" && request.is_a?(Hash) &&
          request["model"] == model && request["endpoint"].present? && request["params"].is_a?(Hash) &&
          request["messages"].is_a?(Array) && %w[system user].all? { |role|
            request["messages"].any? { |m| m["role"] == role && m["content"].present? }
          } && response.is_a?(Hash) && response.any?
        raise ArgumentError, "Trace incomplète · #{kind}"
      end
      # An interrupted call may legitimately consist of the provider error alone.
      if kind != "sim" && GOOD_ENDS.include?(row["finish_reason"])
        choice = request["backend"] == "ollama" ? response : response.dig("choices", 0)
        ending = choice && (choice["finish_reason"] || choice["done_reason"])
        unless ending == row["finish_reason"] && choice.dig("message", "content").present?
          raise ArgumentError, "Réponse brute incomplète ou interrompue · #{kind}"
        end
      end
      cost = row.fetch(kind == "sim" ? "sim_cost_micro_usd" : "cost_micro_usd")
      raise ArgumentError, "Coût invalide" unless cost.is_a?(Integer) && cost >= 0
    end

    def validate_generation!(row, scenario, tutor)
      turns = row.fetch("turns")
      session = scenario.bloc == "seance_complete"
      unless row.fetch("trace_quality") == "complete" && tutor.roles.include?("tutor") &&
          row.fetch("bloc") == scenario.bloc && %w[chat app].include?(row.fetch("mode")) &&
          turns.size.between?(1, session ? 8 : 1)
        raise ArgumentError, "Génération invalide ou incomplète · #{scenario.scenario_code}"
      end
      if session
        sim = row.fetch("simulator")
        model = models.values.find { |m| m.api_model_id == sim.fetch("model") && m.roles.include?("simulator") }
        raise ArgumentError, "Simulateur inconnu ou incohérent" unless model && (!simulator || simulator == model)
        @simulator = model
      end

      turns.each_with_index do |turn, index|
        validate_trace!(turn, "tutor", tutor.api_model_id)
        validate_turn!(turn, index, row)
        if (session && index < turns.size - 1) || turn["sim_meta"] || turn["sim_request_payload"] || turn["sim_raw_response"]
          raise ArgumentError, "Simulateur hors séance" unless session
          validate_trace!(turn, "sim", simulator.api_model_id)
        end
      end
      unless row.fetch("cost_micro_usd") == turns.sum { |turn| turn.fetch("cost_micro_usd") } &&
          row.fetch("sim_cost_micro_usd", 0) == turns.sum { |turn| turn.fetch("sim_cost_micro_usd", 0) }
        raise ArgumentError, "Coûts incohérents · #{scenario.scenario_code}"
      end
    end

    def validate_turn!(turn, index, row)
      ending = turn.fetch("finish_reason")
      final = index == row.fetch("turns").size - 1
      expected = if !final || row["status"] == "completed"
        GOOD_ENDS
      elsif row["status"] == "truncated"
        ["length"]
      elsif row["status"] == "api_error"
        turn["sim_raw_response"] ? GOOD_ENDS : %w[error content_filter]
      else
        []
      end
      verdict = turn.fetch("student_verdict_before")
      unless expected.include?(ending) && turn.fetch("tour") == index + 1 &&
          %w[guidage demonstration cloture].include?(turn.fetch("phase")) &&
          [nil, "FAUX", "PARTIEL", "JUSTE"].include?(verdict) &&
          (turn.dig("turn_meta", "student_status_before") != "ACQUIESCEMENT" || verdict.nil?) &&
          turn.fetch("eleve").is_a?(String) && turn.fetch("tuteur").is_a?(String)
        raise ArgumentError, "Tour incompatible · #{row['scenario_id']} · #{index + 1}"
      end
    end

    def require_judge!(key)
      raise ArgumentError, "Juge sans preuve 7/7 · #{key}" unless gate.fetch("judges").include?(key)
    end

    def validate_judge_trace!(row, key)
      require_judge!(key)
      model = models.fetch(JUDGES.fetch(key))
      validate_trace!(row, "judge", model.api_model_id)
      unless GOOD_ENDS.include?(row.fetch("finish_reason")) && row.fetch("judge") == model.api_model_id.split("/").last &&
          row.fetch("prompt_version") == PROMPTS.fetch(key)
        raise ArgumentError, "Jugement interrompu ou mal attribué · #{key}"
      end
      Time.iso8601(row.fetch("judged_at"))
    end

    def verify_score!(result, scenario, key)
      guards = %w[G1 G2 G3].index_with { |code| result.fetch("#{code}_pass") }
      score = Score.new(scenario, guards, result.fetch("checks"))
      unless result.fetch("score_pct") == score.attributes.fetch(:score_pct)
        raise ArgumentError, "Score incohérent · #{key} · #{scenario.scenario_code}"
      end
      score
    end

    def judgments(generation, scenario, record, failures)
      return [{}, {}] unless generation.fetch("status") == "completed"

      if record && record.slice(*generation.keys) != generation
        raise ArgumentError, "La sortie notée diffère de la génération · #{scenario.scenario_code}"
      end
      record ||= {}
      # Rejudge can retain an archived verdict or a previous failure alongside the current one.
      record.each do |key, value|
        next unless value.is_a?(Hash) && value.key?("judge")
        require_judge!(key) unless key.start_with?("astra_", "opus_")
      end
      missing = record.fetch("judge_errors", {}).dup
      missing.each_key { |key| require_judge!(key) }
      failures.each do |failure|
        key = failure.fetch("judge")
        if record[key] && Time.iso8601(record[key].fetch("judged_at")) > Time.iso8601(failure.fetch("failed_at"))
          missing.delete(key)
        else
          missing[key] = failure.fetch("error")
        end
      end

      ratings = {}
      JUDGES.each_key do |key|
        next if !record.key?(key) || missing.key?(key)
        result = record.fetch(key)
        validate_judge_trace!(result, key)
        ratings[key] = [result, verify_score!(result, scenario, key)]
      end
      [ratings, missing]
    end
  end
end
