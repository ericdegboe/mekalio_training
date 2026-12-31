# frozen_string_literal: true

module MekaV2
  # Source provenance stays immutable. A receipt belongs to the current, resolved
  # exercise only. A course cannot be inferred to be approved from its exercises.
  module CatalogueReview
    LABELS = { "draft" => "Brouillon", "reviewed" => "Relu", "approved" => "Approuvé",
      "archived" => "Archivé" }.freeze
    LEVELS = %w[structure ruby_v2 gemini_independent pedagogy_and_language].freeze
    CONTENT = %w[code curriculum_unit_id lesson_id lineage_group_id pair_code role schema_version
      origin_kind template_engine template_code template_defaults template_payload revision payload
      channels speech_specs probes overrides vision_sheet provenance tags].freeze

    module_function

    def fingerprint(exercise)
      Meka::Exercise.digest(exercise.attributes.slice(*CONTENT))
    end

    def lock_admin!(actor)
      db = ApplicationRecord.connection
      raise "Base hors périmètre" unless Rails.env.local? && db.current_database == "meka_v2_#{Rails.env}"
      ApplicationRecord.connection.execute("SELECT pg_advisory_xact_lock(20261221)")
      unless actor.is_a?(User) && actor.persisted? && User.lock.find_by(id: actor.id)&.can_write_admin?
        raise ArgumentError, "Administrateur actif requis"
      end
    end

    # An individual human decision is never part of automatic reconciliation.
    def decide!(exercise, status:, actor:, revision:, reason:, evidence: nil)
      ApplicationRecord.transaction(requires_new: true) do
        lock_admin!(actor)
        exercise.lock!
        authorized = case status
        when "approved" then exercise.status == "reviewed"
        when "archived" then %w[reviewed approved].include?(exercise.status)
        end
        raise ArgumentError, "Décision invalide" unless authorized && reason.is_a?(String) && reason.strip.present?
        raise ArgumentError, "Révision modifiée" unless revision == exercise.revision
        entry = (evidence || ReviewEvidence.new).entries.fetch(exercise.code)
        verify!(exercise, entry)
        levels = exercise.review_levels.deep_dup
        levels["pedagogy_and_language"] = "passed" if status == "approved"
        levels[status] = { "actor_id" => actor.id, "at" => Time.current.iso8601, "revision" => revision, "reason" => reason.strip }
        exercise.assign_attributes(status: status, review_levels: levels, training_allowed: false, publication_allowed: false)
        exercise.save_catalogue_review!(entry)
      end
    end

    def verify!(exercise, entry, before_edition: nil)
      levels = exercise.review_levels
      raise ReviewEvidence::Invalid, "Justificatif illisible · #{exercise.code}" unless levels.is_a?(Hash)
      receipt = levels["receipt"]
      if exercise.status == "draft" && !receipt && !exercise.training_allowed && !exercise.publication_allowed
        return if levels == Exercise.column_defaults.fetch("review_levels")
        raise ReviewEvidence::Invalid, "Niveaux sans justificatif · #{exercise.code}"
      end
      version = exercise.version_number
      if before_edition
        code = exercise.curriculum_unit.code
        raise ReviewEvidence::Invalid, "Historique incompatible" unless
          CatalogueEditions.for_unit(code).include?(before_edition) && before_edition.version == version + 1
        # The receipt still names the exact prior source and Rails revisions.
        version = Sources.sealed_version(exercise.provenance.fetch("lot"), code)
      end
      expected_receipt = entry&.receipt
      valid = entry && receipt.is_a?(Hash) && receipt.slice(*expected_receipt.keys) == expected_receipt &&
        entry.matches?(exercise.curriculum_unit.code, exercise.provenance["revision"], exercise.revision, version,
          variants_version: exercise.version_number) &&
        (receipt["content_sha256"] == fingerprint(exercise) ||
          CatalogueEditions.retained_fingerprint?(exercise, receipt["content_sha256"])) &&
        receipt["recorded_by_id"].is_a?(Integer) &&
        timestamp?(receipt["recorded_at"]) &&
        entry.passed? == (exercise.status != "draft") && LABELS.key?(exercise.status) &&
        !exercise.publication_allowed && (!exercise.training_allowed || TrainingPolicy.authorized?(exercise))
      expected = entry&.levels
      if exercise.status == "approved" || (exercise.status == "archived" && levels["approved"])
        valid &&= decision?(exercise, "approved")
        expected["pedagogy_and_language"] = "passed" if expected
      end
      valid &&= (exercise.status == "archived" ? decision?(exercise, "archived") : !levels.key?("archived"))
      valid &&= !levels.key?("approved") if %w[draft reviewed].include?(exercise.status)
      unless valid && levels.slice(*LEVELS) == expected
        raise ReviewEvidence::Invalid, "Statut ou justificatif incompatible · #{exercise.code}"
      end
    end

    def decision?(exercise, status)
      decision = exercise.review_levels[status]
      decision.is_a?(Hash) && decision["revision"] == exercise.revision && decision["reason"].present? &&
        decision["actor_id"].is_a?(Integer) && timestamp?(decision["at"])
    end

    def timestamp?(value)
      value.is_a?(String) && Time.iso8601(value).present?
    rescue ArgumentError
      false
    end
  end
end
