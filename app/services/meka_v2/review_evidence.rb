# frozen_string_literal: true

module MekaV2
  # The approved inputs are fixed in code, never taken from a path in a request.
  # A response only proves a review of the exact source + Rails revision pair.
  class ReviewEvidence
    class Invalid < StandardError; end

    HISTORY = "gemini_references_v1"
    HISTORY_SHA = "ee210a80d3e253b3e42620e779e355f41f89bf57fc02e5fa7e57d9036e6a231f"
    PACKS = {
      "gemini_168_v1" => ["c66a77606cf2d519ec9123f6b50ff1cc9b26ab8962440fddbe240d6fb33a661c", 168]
    }.freeze
    CORRECTION = "gemini_15_correctif_v1"
    CORRECTION_SHA = "87274cb465caca0e19d3deeba629ec1f9aaee8c6c94a7e51023e91bd8cade27b"
    RECONCILIATION_SHA = "1bcffaba822f6492b8b41fbfc90bdfdeac5c655e0c74d0c163ee8cba9c0ce246"
    SHA = /\A[0-9a-f]{64}\z/

    Entry = Data.define(:code, :unit, :source, :revision, :lot, :digest, :blind_ids, :answers,
      :verdict, :mode, :observations, :origin, :reconciliation) do
      def matches?(unit_code, source_revision, rails_revision, version)
        unit == unit_code && source == source_revision && revision == rails_revision && version == 1
      end

      def passed? = verdict == "passed"

      def levels
        { "structure" => "passed", "ruby_v2" => "passed", "gemini_independent" => verdict,
          "pedagogy_and_language" => lot == HISTORY ? "pending" : verdict }
      end

      def receipt
        raise Invalid, "Auto-vérification seule" if mode == "self_check"
        grade = unit.split("-")[1]
        subject = { "M" => "MATH", "R" => "READ", "CT" => "CT" }.fetch(unit.split("-").first)
        folder = Sources.catalogue(subject, grade)
        variants = Sources.units(subject, grade).join(unit, "variants.json").relative_path_from(folder)
        { "lot" => lot, "sha256" => digest, "reviewer" => (mode == "cross_check" ? "Astra" : "Gemini"), "mode" => mode,
          "code" => code, "unit" => unit, "source_revision" => source, "rails_revision" => revision,
          "manifest_sha256" => Sources.stamp(subject, unit),
          "variants_sha256" => (Sources.members(folder).fetch(variants.to_s) if mode != "reference"),
          "blind_ids" => blind_ids, "origin" => origin, "reconciliation" => reconciliation }.compact
      end
    end

    attr_reader :entries

    # Called during a full preview and repeated under the write lock. The order
    # of blind_ids is arbitrary, and the reference is not always the first card.
    def verify_answers!(exercise)
      entry = entries.fetch(exercise.code)
      folder = Sources.units(exercise.curriculum_unit.subject, entry.unit.split("-")[1]).join(entry.unit)
      verify_neighbor!(entry, exercise.payload, folder) if entry.reconciliation&.fetch("kind") == "unchanged"
      if entry.lot == HISTORY
        check_answer!(exercise.payload, entry.answers, entry.code)
        return
      end

      verify_cards!(entry, exercise.payload, Sources.json(folder.join("variants.json")),
        Sources.json(folder.join("review.json")), (Sources.json(folder.join("blind.json")) if entry.unit.start_with?("M-")))
    end

    def verify_cards!(entry, payload, variants, review, blind = nil)
      model = (variants["models"] || variants.fetch("variants")).find { |v| v["reference_id"] == entry.code }
      raise Invalid, "Variantes incohérentes · #{entry.code}" unless model && model["reference_revision"] == entry.source
      versions = model.fetch("versions")
      if entry.unit.start_with?("M-")
        faces = blind.fetch("items")
        ids = [payload, *versions.pluck("exercise")].map do |record|
          step = record.fetch("steps").first
          faces.select { |f| f["scene"] == step["scene"] && f["prompt"] == step["prompt"] }.sole.fetch("id")
        end
      else
        ref = (review["references"] || review.fetch("tasks")).find { |r| (r["reference_id"] || r["exercise_id"]) == entry.code }
        raise Invalid, "Référence introuvable · #{entry.code}" unless ref
        ids = [ref.fetch("blind_id"), *versions.pluck("blind_id")]
      end
      raise Invalid, "Cartes incohérentes · #{entry.code}" unless ids.sort == entry.blind_ids.sort
      [payload, *versions.pluck("exercise")].zip(ids).each do |record, id|
        check_answer!(record, entry.answers.fetch(id), id)
      end
    end

    def initialize(history: Rails.root.join("vendor/meka_v2/reviews"), packs: Rails.root.parent.join("docs/validation_catalogue"))
      @entries = {}
      @ids = Set.new
      load_history(history)
      PACKS.each { |lot, (sha, count)| load_pack(packs.join(lot), lot, sha, count).each { |entry| register(entry) } }
      reconcile!(history, packs)
      @entries.freeze
    rescue SystemCallError, JSON::ParserError, KeyError, TypeError => e
      raise Invalid, "Preuves indisponibles ou incomplètes · #{e.message}"
    end

    private

    # Gemini signed the new source against the previous Rails revision. Join both
    # sides only through the independently checked, pinned reconciliation.
    def reconcile!(directory, packs)
      record = JSON.parse(verified(directory.join("rapprochement_15_v1.json"), RECONCILIATION_SHA))
      rows = record.fetch("exercises")
      corrections = load_pack(packs.join(CORRECTION), CORRECTION, CORRECTION_SHA, 15).index_by(&:code)
      unless record["schema"] == "meka.review-reconciliation/1" && record["reviewer"] == "Astra" &&
          record["packet_sha256"] == CORRECTION_SHA &&
          record.fetch("catalogues") == %w[lecture critique].index_with { |s| Sources::MANIFESTS.fetch("catalogue_#{s}") } &&
          rows.values.pluck("kind").tally == { "correction" => 15, "unchanged" => 34 } &&
          rows.select { |_, r| r["kind"] == "correction" }.keys.sort == corrections.keys.sort &&
          entries.values.reject(&:passed?).all? { |entry| corrections.key?(entry.code) }
        raise Invalid, "Périmètre du rapprochement invalide"
      end
      rows.each do |key, row|
        previous = entries.fetch(key)
        unless [previous.source, previous.revision] == row.values_at("source_before", "rails_before") &&
            row.values_at("source_after", "rails_after").all? { |value| SHA.match?(value) }
          raise Invalid, "Révision de départ incorrecte · #{key}"
        end
        trace = row.except("source_after", "rails_after").merge("sha256" => RECONCILIATION_SHA,
          "reviewer" => record["reviewer"], "date" => record["date"], "previous_lot" => previous.lot,
          "previous_sha256" => previous.digest, "previous_verdict" => previous.verdict)
        if (correction = corrections[key])
          answers = correction.answers.transform_values { |fields| fields.transform_values { |v| v.is_a?(Array) ? v.sort : v } }
          unless correction.passed? && correction.unit == previous.unit && correction.revision == previous.revision &&
              correction.source == row["source_after"] && Meka::Exercise.digest(answers) == row.fetch("answers_sha256")
            raise Invalid, "Auto-vérification incompatible · #{key}"
          end
          trace["author_self_check"] = record.fetch("author_self_check")
          entry = correction.with(mode: "cross_check", observations: correction.observations.slice(1, 1))
        else
          raise Invalid, "Référence voisine sans preuve · #{key}" unless previous.passed?
          entry = previous
        end
        entries[key] = entry.with(source: row.fetch("source_after"), revision: row.fetch("rails_after"), reconciliation: trace)
      end
      ids = entries.values.flat_map(&:blind_ids)
      raise Invalid, "Identifiants de cartes en doublon" unless ids.size == 3798 && ids.uniq.size == ids.size
    end

    # Only the common batch digest and seed metadata may differ on a neighbor.
    def verify_neighbor!(entry, payload, folder)
      models = Sources.json(folder.join("variants.json"))
      row = (models["models"] || models.fetch("variants")).find { |model| model["reference_id"] == entry.code }
      versions = row.fetch("versions").map { |v| v.except("model_sha256", "seed") }.sort_by { |v| v.fetch("blind_id") }
      normalized = payload.deep_merge("source" => { "sha256" => nil })
      unless row["reference_revision"] == entry.source && versions.size == 3 &&
          Meka::Exercise.digest(versions) == entry.reconciliation.fetch("variants_content_sha256") &&
          Meka::Exercise.digest(normalized) == entry.reconciliation.fetch("reference_content_sha256")
        raise Invalid, "Exercice voisin modifié · #{entry.code}"
      end
    end

    def check_answer!(payload, answers, code)
      keys = payload.fetch("interaction").fetch("fields").pluck("id")
      unless answers.keys.sort == keys.sort && Grading.grade(payload, answers).fetch(:status) == "juste"
        raise Invalid, "Réponse indépendante incohérente · #{code}"
      end
    end

    def verified(path, hash)
      raw = path.binread
      raise Invalid, "Empreinte incorrecte · #{path.basename}" unless Digest::SHA256.hexdigest(raw) == hash
      raw
    end

    def register(entry)
      unless entry.source.match?(SHA) && entry.revision.match?(SHA) && entry.answers.is_a?(Hash) &&
          entry.answers.any? && entry.blind_ids.all? { |id| id.present? && @ids.add?(id) } &&
          !@entries.key?(entry.code)
        raise Invalid, "Preuve dupliquée ou incomplète · #{entry.code}"
      end
      @entries[entry.code] = entry
    end

    def load_history(directory)
      data = JSON.parse(verified(directory.join("#{HISTORY}.json"), HISTORY_SHA))
      raise Invalid, "Historique incomplet" unless data.fetch("schema") == "meka.historical-references/1" &&
        data.fetch("reviewer") == "Gemini" && data.fetch("references").size == 3126
      data.fetch("references").each do |row|
        name = row.fetch("source")
        hash = data.fetch("sources").fetch(name)
        raise Invalid, "Origine non vérifiable" unless hash.match?(SHA)
        register Entry.new(row.fetch("exercise_id"), row.fetch("unit_id"), row.fetch("source_revision"),
          row.fetch("rails_revision"), HISTORY, HISTORY_SHA, [row.fetch("blind_id")], row.fetch("answers"),
          "passed", "reference", [], { "file" => name, "sha256" => hash }, nil)
      end
    end

    def load_pack(directory, lot, hash, count)
      files = verified(directory.join("SHA256SUMS"), hash).lines.to_h do |line|
        sha, name = line.chomp.split(/\s+/, 2)
        [name, sha]
      end
      docs = %w[phase1_blind.json phase2_reconciliation.json RAPPORT_VALIDATION.md]
      raise Invalid, "Manifeste incomplet" unless files.keys.sort == docs.sort
      raw, reconciled, = docs.map { |name| verified(directory.join(name), files.fetch(name)) }
      one = JSON.parse(raw)
      two = JSON.parse(reconciled)
      cards = one.fetch("responses").index_by { |r| r.fetch("blind_id") }
      unless one.fetch("schema") == "meka.blind-review/1" && two.fetch("schema") == "meka.catalogue-review/1" &&
          [one, two].all? { |d| d.fetch("reviewer") == "Gemini" } &&
          two.fetch("phase1_sha256") == files.fetch("phase1_blind.json") &&
          cards.size == count * 4 && one.fetch("responses").size == cards.size && two.fetch("exercises").size == count
        raise Invalid, "Phases incompatibles · #{lot}"
      end
      two.fetch("exercises").map do |row|
        ids = row.fetch("blind_ids")
        responses = ids.map { |id| cards.fetch(id) }
        result = row.fetch("verdict")
        unless ids.size == 4 && %w[passed needs_review failed].include?(result) &&
            (result != "passed" || (row.fetch("answers_match") == true &&
              row.values_at("pedagogy_and_language", "gemini_independent") == %w[passed passed]))
          raise Invalid, "Verdict incohérent · #{row.fetch('exercise_id')}"
        end
        mode = if lot == CORRECTION
          "self_check"
        elsif row.fetch("observations").first.to_s.start_with?("[Réserve connue")
          "arbitration"
        else
          "blind"
        end
        answers = responses.to_h { |r| [r.fetch("blind_id"), r.fetch("answers")] }
        Entry.new(row.fetch("exercise_id"), row.fetch("unit_id"), row.fetch("source_revision"),
          row.fetch("rails_revision"), lot, hash, ids, answers, result, mode,
          row.fetch("observations"), nil, nil)
      end
    end
  end
end
