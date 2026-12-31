module Research
  class Verifier
    def self.check!
      archive = Archive.new(Registry.root).verify!
      ResearchHypothesis.find_each do |record|
        path = "hypotheses/#{record.code}/hypothesis.json"
        data = JSON.parse(archive.root.join(path).binread)
        expected = ResearchHypothesis.new(data.slice(*Registry::FIELDS))
        unless archive.hashes.key?(path) && record.attributes.slice(*Registry::FIELDS) == expected.attributes.slice(*Registry::FIELDS)
          raise Archive::Error, "Fiche divergente · #{record.code}"
        end
      end
      ResearchRun.find_each do |run|
        check_manifest!(archive, run)
        if run.kind == "training" && run.status == "completed"
          path = "#{run.config.fetch('model_path')}/adapter/adapter_model.safetensors"
          raise Archive::Error, "Adaptateur divergent." unless archive.hashes[path] == run.adapter_sha256
        end
        next unless run.kind == "distillation"
        sources = run.conversations.pluck(:code, :content_sha256).to_h
        file = archive.root.join(File.dirname(run.manifest_path), "conversations.jsonl")
        if file.file?
          file.each_line do |line|
            row = JSON.parse(line)
            unless sources.delete(row.fetch("code")) == Meka::Exercise.digest(row.slice(*Importer::CONVERSATION_FIELDS))
              raise Archive::Error, "Conversation divergente · #{row['code']}"
            end
          end
        end
        raise Archive::Error, "Conversations manquantes." unless sources.empty?
      end
      SftDataset.find_each do |dataset|
        check_manifest!(archive, dataset)
        items = dataset.items.includes(:conversation).to_a
        raise Archive::Error, "Couverture divergente." unless Coverage.compute(items) == dataset.coverage_summary
        by_code = items.index_by(&:code)
        dir = archive.root.join(File.dirname(dataset.manifest_path))
        %w[train.jsonl validation.jsonl tokens.jsonl].each do |name|
          file = dir.join(name)
          expected = dataset.source_manifest.fetch("sha256").fetch(name)
          raise Archive::Error, "Fichier divergent · #{name}" unless archive.hashes[file.relative_path_from(archive.root).to_s] == expected
          next if name == "tokens.jsonl"
          file.each_line do |line|
            row = JSON.parse(line)
            item = by_code.delete(row.fetch("id"))
            unless item && "#{item.split}.jsonl" == name && item.messages == row["messages"] && item.content_sha256 == Meka::Exercise.digest(row)
              raise Archive::Error, "Exemple divergent · #{row['id']}"
            end
          end
        end
        raise Archive::Error, "Exemples manquants." unless by_code.empty?
      end
      archive
    end

    def self.check_manifest!(archive, record)
      unless archive.hashes[record.manifest_path] == record.manifest_sha256
        raise Archive::Error, "Manifeste divergent · #{record.code}"
      end
    end
  end
end
