# frozen_string_literal: true

module MekaV2
  # Only the adjudicated RC7 reference set. Variants and later edits need a new assessment.
  class ComplexityImport
    SOURCE = Rails.root.parent.join("docs/arbitrage_s_catalogue_v1_1/arbitrage_humain/notation_s_3294.candidat.json")
    SHA256 = "30addd5bd3648abbf972c133fc10a69a49bf87cf36fcfe6aa360407d79b92370"
    EDITION = "e26b7514fe9289ded22f82a95a025fc02214634308e5094154857e6091c7e093"
    VERSION = "S/1.1"
    COUNTS = { "S1" => 1017, "S2" => 2021, "S3" => 184, nil => 72 }.freeze
    IPA_SOURCE = Rails.root.join("config/meka/s_1_1_rc7_ipa.json")
    IPA_SHA256 = "ee518a0c0e7c4f393814c2a0a0089e6e86d40ec498e409373b740e0c9846efa5"
    IPA_DECISION = "theoretical_ipa"
    class Conflict < StandardError; end

    def initialize(path = SOURCE)
      raw = File.binread(path)
      raise Conflict, "Fichier S non reconnu" unless Digest::SHA256.hexdigest(raw) == SHA256
      data = JSON.parse(raw)
      @rubric_sha = data.fetch("sources").fetch("MEKA-V2-GRILLE-ST-v1.1.md")
      @items = data.fetch("items")
      unless data.values_at("rubric", "scope", "state") == [VERSION, "RC7_reference_only", "adjudicated_candidate_no_import"] &&
          @items.pluck("s_level").tally == COUNTS && @items.pluck("exercise_code").uniq.size == 3294
        raise Conflict, "Lot S incomplet"
      end
    end

    def run!(apply: false, include_ipa: false)
      db = ApplicationRecord.connection
      unless Rails.env.local? && db.current_database == "meka_v2_#{Rails.env}" && CatalogueEditions::PIN == EDITION
        raise Conflict, "Base ou édition hors périmètre RC7"
      end

      ApplicationRecord.transaction(requires_new: true) do
        db.execute("SELECT pg_advisory_xact_lock(20261221)") if apply
        scope = Exercise.where(role: "LEARNING")
        scope = scope.lock("FOR SHARE") if apply
        exercises = scope.preload(curriculum_unit: :grade_level).index_by(&:code)
        raise Conflict, "Catalogue incomplet" unless exercises.size == @items.size
        blocked = Exercise.where(role: "LEARNING").where(Pupil::Voice.blocked_sql).pluck(:code).to_set
        ratings = ExerciseComplexityRating.where(rubric_version: VERSION)
        ipa_stored = ratings.where(decision: IPA_DECISION).exists?
        ipa = (include_ipa || ipa_stored) ? ipa_items : {}
        if ipa.any? && ipa.keys.to_set != blocked
          raise Conflict, "Périmètre phonétique différent"
        end
        rows = @items.filter_map do |item|
          code = item.fetch("exercise_code")
          exercise = exercises.fetch(code) { raise Conflict, "Exercice absent · #{code}" }
          attributes_for(item, exercise, blocked.include?(code), ipa[code])
        end

        inserted = 0
        if include_ipa && !ipa_stored
          verify_rows!(ratings, rows.reject { |row| row[:decision] == IPA_DECISION })
          if apply
            supplement = rows.select { |row| row[:decision] == IPA_DECISION }
            ExerciseComplexityRating.insert_all!(supplement)
            ratings.reset # Discard the 3,222 rows loaded by the pre-insert check.
            inserted = supplement.size
          end
        elsif apply && !ratings.exists?
          rows.each_slice(500) { |batch| ExerciseComplexityRating.insert_all!(batch) }
          inserted = rows.size
        end
        if apply || ipa_stored || (!include_ipa && ratings.exists?)
          verify_rows!(ratings, rows)
        end
        { version: VERSION, source_sha256: SHA256, rated: rows.size, audio_blocked: blocked.size,
          theoretical_ipa: ipa.size, ipa_sha256: (IPA_SHA256 if ipa.any?),
          levels: rows.pluck(:s_level).tally, inserted: inserted, stored: ratings.count }
      end
    end

    private

    def verify_rows!(ratings, rows)
      existing = ratings.index_by(&:exercise_id)
      raise Conflict, "Lot S partiel" unless existing.size == rows.size && ratings.count == rows.size
      rows.each do |row|
        rating = existing[row[:exercise_id]]
        unless rating && row.all? { |key, value| rating[key] == value }
          raise Conflict, "Note différente · #{row[:references_used].fetch('blind_id')}"
        end
      end
    end

    def ipa_items
      raw = IPA_SOURCE.binread
      raise Conflict, "Empreinte phonétique différente" unless Digest::SHA256.hexdigest(raw) == IPA_SHA256
      data = JSON.parse(raw)
      items = data.fetch("items")
      unless data.values_at("rubric", "scope", "decision", "base_sha256") == [VERSION, "RC7_reference_only", IPA_DECISION, SHA256] &&
          items.size == 72 && items.sum { |item| item.fetch("cues").size } == 336
        raise Conflict, "Complément phonétique incorrect"
      end
      items.index_by { |item| item.fetch("exercise_code") }
    end

    def attributes_for(item, exercise, blocked, ipa)
      unit = exercise.curriculum_unit
      expected = [unit.code, unit.subject, unit.grade_level.code, exercise.revision, exercise.provenance.fetch("revision")]
      unless item.values_at("unit_code", "subject", "grade", "exercise_revision", "catalogue_revision") == expected &&
          exercise.revision == Meka::Exercise.digest(exercise.payload) &&
          exercise.version_number == Sources.sealed_version(exercise.provenance.fetch("lot"), unit.code)
        raise Conflict, "Révision différente · #{exercise.code}"
      end
      unless blocked == item.fetch("s_level").nil? && blocked == (item.fetch("decision") == "audio_blocked")
        raise Conflict, "État audio différent · #{exercise.code}"
      end
      return if blocked && !ipa

      if ipa
        keys = %w[exercise_revision catalogue_revision public_task_sha256 task_prompt]
        cues = Pupil::Voice.bindings(exercise).map do |binding|
          binding.slice("field_id", "stimulus_id").merge("ipa" => binding.dig("stimulus_spec", "ipa"))
        end
        unless blocked && item.slice(*keys) == ipa.slice(*keys) && cues == ipa.fetch("cues")
          raise Conflict, "Transcription différente · #{exercise.code}"
        end
        item = item.merge("decision" => IPA_DECISION, "s_level" => ipa.fetch("s_level"),
          "justification" => ipa.fetch("justification"))
      end

      { exercise_id: exercise.id, exercise_version: exercise.version_number, exercise_revision: exercise.revision,
        catalogue_revision: item.fetch("catalogue_revision"), public_task_sha256: item.fetch("public_task_sha256"),
        rubric_version: VERSION, rubric_sha256: @rubric_sha, source_sha256: ipa ? IPA_SHA256 : SHA256,
        s_level: item.fetch("s_level"), decision: item.fetch("decision"), justification: item.fetch("justification"),
        references_used: item.slice("blind_id", "calibration_id", "review_id", "precedent_id").compact }
    end
  end
end
