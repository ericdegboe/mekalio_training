module Research
  class Registry
    Error = Archive::Error
    FIELDS = (ResearchHypothesis::PROTOCOL + %w[status verdict findings limitations decision next_question]).freeze

    def self.root
      return Rails.root.join("tmp/research-test-#{Process.pid}") if Rails.env.test?
      Rails.root.parent.join("experiments")
    end

    # Check just the optional plan on this page. The weights stay off the request path.
    def self.plan_for(record)
      name = "hypotheses/#{record.code}/plan.json"
      path = root.join(name)
      return unless path.file? && !path.symlink?

      bytes = path.binread
      expected = "#{Digest::SHA256.hexdigest(bytes)}  #{name}"
      return unless root.join(Archive::INDEX).each_line.any? { |line| line.chomp == expected }

      plan = JSON.parse(bytes)
      plan if plan.is_a?(Hash) && plan["hypothesis_code"] == record.code && plan["items"].is_a?(Array)
    rescue JSON::ParserError, Errno::ENOENT
      nil
    end

    def self.save!(record)
      archive = Archive.new(root)
      archive.transaction do
        record.save!
        write_hypothesis(archive, record)
      end
      record
    rescue SystemCallError
      raise Error, "Écriture impossible sur le disque. La fiche n’a pas été modifiée."
    end

    def self.freeze_dataset!(code)
      archive = Archive.new(root)
      archive.transaction do
        dataset = SftDataset.find_by!(code: code)
        if dataset.status == "draft"
          path = dataset.manifest_path
          raise Error, "Manifeste divergent." unless archive.hashes[path] == dataset.manifest_sha256
          data = JSON.parse(archive.root.join(path).binread)
          archive.write(path, JSON.pretty_generate(data.merge("status" => "frozen")) + "\n")
          dataset.seal!(manifest_sha256: archive.hashes[path])
        end
        dataset
      end
    end

    # Registers a start only. No worker, paid request or training is triggered.
    def self.start!(hypothesis_code:, code:, kind:, title:, dataset_code: nil, source_model_run_code: nil)
      archive = Archive.new(root)
      archive.transaction do
        hypothesis = ResearchHypothesis.find_by!(code: hypothesis_code)
        dataset = SftDataset.find_by!(code: dataset_code) if dataset_code.present?
        source = ResearchRun.find_by!(code: source_model_run_code) if source_model_run_code.present?
        raise Error, "Lot non autorisé pour un nouvel entraînement." if kind == "training" && !dataset&.authorized_for_training?
        path = "hypotheses/#{hypothesis.code}/runs/#{code}/manifest.json"
        raise Error, "Code déjà utilisé." if archive.hashes.key?(path)
        data = { code: code, title: title, kind: kind, status: "running", started_at: Time.current.iso8601 }
        payload = JSON.pretty_generate(data.merge(dataset_code: dataset_code, source_model_run_code: source_model_run_code).compact) + "\n"
        run = hypothesis.runs.create!(data.merge(dataset: dataset, source_model_run: source,
          manifest_path: path, manifest_sha256: Digest::SHA256.hexdigest(payload)))
        archive.write(path, payload)
        write_hypothesis(archive, hypothesis.reload)
        run
      end
    end

    def self.write_hypothesis(archive, record, json: true)
      dir = "hypotheses/#{record.code}"
      if json
        data = record.attributes.slice(*FIELDS).merge("locked_at" => record.locked_at&.iso8601(6))
        archive.write("#{dir}/hypothesis.json", JSON.pretty_generate(data.as_json) + "\n")
      end
      note = record.retrospective? ? "Reconstitution rétrospective." : "Protocole de recherche."
      note += " [Plan des dialogues](plan.json)" if archive.hashes.key?("#{dir}/plan.json")
      runs = record.runs.order(:code).map { |run| "- [#{run.code} · #{run.title}](runs/#{run.code}/manifest.json)" }
      archive.write("#{dir}/README.md", <<~MD)
        # #{record.code} · #{record.title}

        #{note} #{record.protocol_locked? ? "Critères figés." : "Brouillon."}

        #{record.hypothesis}

        #{record.rationale}

        ## Référence

        #{record.baseline}

        ## Critères de décision

        #{record.success_criteria}

        ## Exécutions

        #{runs.join("\n").presence || "Aucune exécution enregistrée."}
      MD
      return unless record.status == "completed"

      archive.write("#{dir}/findings.md", <<~MD)
        # #{record.code} · Enseignements

        #{record.findings}

        ## Limites

        #{record.limitations}

        ## Décision

        #{record.decision}

        ## Question suivante

        #{record.next_question}
      MD
    end
  end
end
