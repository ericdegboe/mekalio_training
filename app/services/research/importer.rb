module Research
  # Local archives are data, never executable instructions. No training or permission change here.
  class Importer
    Error = Archive::Error
    RUN_FIELDS = %w[code kind title status config results cost_micro_usd colab_units adapter_sha256 started_at finished_at].freeze
    CONVERSATION_FIELDS = %w[code exercise_code exercise_revision private_teacher_context_sha256 grade subject mode
      status turn_count messages trace score_pct rejection_reason].freeze
    ITEM_FIELDS = %w[code split item_kind format messages turn_count token_count assistant_token_count trajectory].freeze

    def initialize(dir)
      @input = Archive.new(dir)
      @archive = Archive.new(Registry.root)
      @replace = []
    end

    def run!
      @input.verify!
      @archive.transaction do
        @hypotheses = paths(%r{\Ahypotheses/[^/]+/hypothesis\.json\z}).map { |path| open_hypothesis(path) }
        runs = paths(%r{\Ahypotheses/[^/]+/runs/[^/]+/manifest\.json\z}).to_h { |key| [key, read(key)] }
        datasets = paths(%r{\Adatasets/[^/]+/manifest\.json\z})
        raise Error, "Aucun document à importer." if @hypotheses.empty? && runs.empty? && datasets.empty?

        ordered = runs.group_by { |_, data| data.fetch("kind") == "distillation" }
        Array(ordered[true]).each { |path, data| import_run(path, data) }
        datasets.each { |path| import_dataset(path) }
        Array(ordered[false]).sort_by { |path, data| [data["kind"] == "training" ? 0 : 1, path] }
          .each { |path, data| import_run(path, data) }
        @archive.merge!(@input, replace: @replace)
        @hypotheses.each { |record, data| close_hypothesis(record.reload, data) }
        runs.keys.map { |path| path.split("/")[1] }.uniq.each do |code|
          record = ResearchHypothesis.find_by!(code: code)
          Registry.write_hypothesis(@archive, record, json: @hypotheses.none? { |h, _| h.code == code })
        end
      end
    end

    private

    def paths(pattern) = @input.hashes.keys.grep(pattern).sort
    def read(path) = JSON.parse(@input.root.join(path).binread)
    def rows(path)
      raise Error, "Fichier absent du paquet · #{path}" unless @input.hashes.key?(path)
      @input.root.join(path).each_line.map { |line| JSON.parse(line) }
    end

    def open_hypothesis(path)
      data = read(path)
      raise Error, "Hypothèse mal classée." unless data.fetch("code") == path.split("/")[1]
      record = ResearchHypothesis.find_by(code: data["code"])
      if record
        expected = ResearchHypothesis.new(data.slice(*ResearchHypothesis::PROTOCOL))
        unless record.attributes.slice(*ResearchHypothesis::PROTOCOL) == expected.attributes.slice(*ResearchHypothesis::PROTOCOL)
          raise Error, "Le protocole de #{record.code} a changé."
        end
      else
        record = ResearchHypothesis.new(data.slice(*ResearchHypothesis::PROTOCOL))
        if data["locked_at"]
          record.assign_attributes(status: "running", locked_at: data["locked_at"])
        end
        record.save!
      end
      [record, data]
    end

    def close_hypothesis(record, data)
      target = data.fetch("status")
      fields = data.slice("verdict", "findings", "limitations", "decision", "next_question")
      if target == "completed" && record.status != "completed"
        record.update!(fields.merge(status: target))
      elsif target != record.status || fields.any? { |key, value| record[key] != value }
        raise Error, "État incompatible pour #{record.code}."
      end
      Registry.write_hypothesis(@archive, record, json: false)
    end

    def import_run(path, data)
      hypothesis_code, code = path.split("/").values_at(1, 3)
      raise Error, "Exécution mal classée." unless code == data.fetch("code")
      hypothesis = ResearchHypothesis.find_by!(code: hypothesis_code)
      digest = @input.hashes.fetch(path)
      run = ResearchRun.find_or_initialize_by(code: code)
      if run.persisted?
        raise Error, "Réaffectation impossible." unless run.hypothesis_id == hypothesis.id
        return if run.manifest_sha256 == digest
        raise Error, "Exécution déjà archivée · #{code}" unless run.status == "running" && data["status"] != "running"
        @replace << path
      end
      run.assign_attributes(data.slice(*RUN_FIELDS))
      run.assign_attributes(hypothesis: hypothesis, manifest_path: path, manifest_sha256: digest)
      run.dataset = SftDataset.find_by!(code: data["dataset_code"]) if data["dataset_code"]
      run.source_model_run = ResearchRun.find_by!(code: data["source_model_run_code"]) if data["source_model_run_code"]
      run.konibench_run = Konibench::Run.find_by!(code: data["konibench_run_code"]) if data["konibench_run_code"]
      if run.kind == "training" && run.status == "completed"
        model = run.config.fetch("model_path")
        weights = "#{model}/adapter/adapter_model.safetensors"
        raise Error, "Poids différents de l’entraînement." unless model.start_with?("models/") &&
          run.adapter_sha256 == (@input.hashes[weights] || @archive.hashes[weights])
      end
      run.save!
      name = File.join(File.dirname(path), "conversations.jsonl")
      if run.kind == "distillation" && (@input.hashes.key?(name) || run.results["processed"].to_i.positive?)
        import_conversations(run, name)
      end
    end

    def import_conversations(run, name)
      data = rows(name)
      codes = data.pluck("exercise_code").uniq
      exercises = Exercise.where(code: codes).index_by(&:code)
      if run.results["processed"] && run.results["processed"] != data.size
        raise Error, "Nombre de conversations incorrect pour #{run.code}."
      end
      data.each do |row|
        attrs = row.slice(*CONVERSATION_FIELDS)
        audit = row.dig("trace", "audit") || {}
        checks = { "exercise_code" => "exercise_code", "revision" => "exercise_revision",
          "prive_professeur_sha256" => "private_teacher_context_sha256", "conversation_id" => "code" }
        if checks.any? { |key, field| audit.key?(key) && audit[key] != row[field] }
          raise Error, "La trace ne correspond pas à la conversation."
        end
        if row["status"] == "admitted"
          expected = row.dig("trace", "audit", "voice_judge", "judged_messages_sha256") ||
            row.dig("trace", "audit", "judged_messages_sha256")
          raise Error, "Conversation différente du jugement." if expected && Meka::Exercise.digest(row["messages"]) != expected
        end
        run.conversations.create!(attrs.merge(exercise: exercises[row.fetch("exercise_code")],
          content_sha256: Meka::Exercise.digest(attrs)))
      end
    end

    def import_dataset(path)
      data = read(path)
      code = data.fetch("code")
      raise Error, "Lot mal classé." unless code == path.split("/")[1]
      digest = @input.hashes.fetch(path)
      existing = SftDataset.find_by(code: code)
      if existing
        raise Error, "Lot modifié · #{code}" unless existing.manifest_sha256 == digest
        return
      end
      dataset = SftDataset.create!(data.slice("code", "name", "source_manifest").merge(manifest_path: path, manifest_sha256: digest))
      dir = File.dirname(path)
      public_rows = {}
      splits = {}
      tokens = {}
      %w[train validation tokens].each do |key|
        name = "#{key}.jsonl"
        file = "#{dir}/#{name}"
        unless dataset.source_manifest.fetch("sha256").fetch(name) == @input.hashes.fetch(file)
          raise Error, "Empreinte du fichier #{name} incorrecte."
        end
        rows(file).each do |row|
          id = row.fetch("id")
          if key == "tokens"
            raise Error, "Jetons en double." if tokens.key?(id)
            tokens[id] = row.fetch("input_ids").size
          else
            unit = row.fetch("unite")
            raise Error, "Unité partagée entre entraînement et validation." if (splits[unit] ||= key) != key
            raise Error, "Exemple en double." if public_rows.key?(id)
            public_rows[id] = [key, row]
          end
        end
      end
      used_units = {}
      rows("#{dir}/items.jsonl").each do |attrs|
        id = attrs.fetch("code")
        split, public_row = public_rows.delete(id)
        run = ResearchRun.find_by!(code: attrs.fetch("run_code"))
        source = run.conversations.find_by!(code: attrs.fetch("conversation_code"))
        decision = attrs["item_kind"] == "decision"
        reference = [source.code, source.exercise_code, source.exercise_revision, decision ? "decision" : source.mode,
          source.grade, source.subject, attrs["messages"]]
        unless public_row && split == attrs["split"] && tokens.delete(id) == attrs["token_count"] &&
            public_row.values_at("conversation_id", "exercice", "revision", "type", "classe", "matiere", "messages") == reference
          raise Error, "Exemple sans correspondance · #{id}"
        end
        unit = source.trace.dig("audit", "unit_code") || source.exercise&.curriculum_unit&.code
        if (unit && unit != public_row["unite"]) || (used_units[source.exercise_code] ||= split) != split
          raise Error, "Unité ou répartition incohérente · #{id}"
        end
        check_source!(source, attrs)
        dataset.items.create!(attrs.slice(*ITEM_FIELDS).merge(conversation: source, content_sha256: Meka::Exercise.digest(public_row)))
      end
      raise Error, "Lot incomplet." unless public_rows.empty? && tokens.empty?
      case data.fetch("status")
      when "frozen" then dataset.seal!
      when "draft" then dataset.update!(coverage_summary: Coverage.compute(dataset.items.includes(:conversation)))
      else raise Error, "État du lot invalide."
      end
    end

    def check_source!(source, attrs)
      messages = attrs.fetch("messages")
      if attrs["item_kind"] == "decision"
        decision = Array(source.trace["decisions"]).find { |d| d["decision_id"] == attrs["code"] }
        raise Error, "Décision sans preuve." unless decision && decision["messages"] == messages
      else
        answers = ->(list) { list.select { |m| m["role"] == "assistant" }.pluck("content") }
        raise Error, "Voix différente de la source." unless answers.call(source.messages) == answers.call(messages)
        if source.mode != "chat"
          trajectory = Coverage.contexts(messages).pluck("mode_attendu").join(" → ")
          raise Error, "Trajectoire incohérente." unless attrs["trajectory"] == trajectory
        end
      end
    end
  end
end
