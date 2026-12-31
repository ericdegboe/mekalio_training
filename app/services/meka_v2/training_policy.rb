# frozen_string_literal: true

require "openssl"

module MekaV2
  # A proposal can exclude material, but only a separately signed and pinned release can authorize it.
  module TrainingPolicy
    module_function

    PROPOSAL = Rails.root.join("config/meka/sft_pilot_v3.json")
    PROPOSAL_SHA256 = "5b37c32632f30832dfc3fb79cde54ea1132546abde3ed2253759aa591610f782"
    MANIFEST_SHA256 = "24602063d0a9265d8cebd17c6e3bc8cb117dff7c3c9a27443d3b4d0ee6c766a1"
    MAP = Rails.root.parent.join("docs/konibench_v2_carte_270.json")
    MANIFEST = Rails.root.join("config/meka/sft_release.json")

    def exclusions
      @exclusions ||= begin
        raw = MAP.binread
        unless Digest::SHA256.hexdigest(raw) == Konibench::BankImporter::MAP_SHA256
          raise ReviewEvidence::Invalid, "Carte KoniBench modifiée"
        end
        codes = JSON.parse(raw).fetch("holdout_units_exclues_finetuning").pluck("unit_id").to_set
        raise ReviewEvidence::Invalid, "Réserve KoniBench incomplète" unless codes.size == 54 && codes.add?("R-CP2-F04")
        codes.freeze
      end
    end

    def proposal
      raw = PROPOSAL.binread
      raise ReviewEvidence::Invalid, "Sélection SFT modifiée" unless Digest::SHA256.hexdigest(raw) == PROPOSAL_SHA256

      JSON.parse(raw)
    end

    def exclusion_reason(unit_code, exercise_code, selection = proposal)
      return "exclu pour cette unité" if exclusions.include?(unit_code)
      return "exclu · unité réservée à la sonde mémoire" if selection.fetch("memory_probe").key?(unit_code)
      return "exclu pour reprise de six mots" if selection.fetch("excluded_for_overlap").include?(exercise_code)

      nil
    end

    def signature(document)
      key = Rails.application.key_generator.generate_key("meka.sft-release.v1", 32)
      OpenSSL::HMAC.hexdigest("SHA256", key, Meka::Exercise.digest(document))
    end

    def release!
      raise ReviewEvidence::Invalid, "Aucune autorisation SFT épinglée" unless MANIFEST_SHA256
      raw = MANIFEST.binread
      raise ReviewEvidence::Invalid, "Empreinte du manifeste incorrecte" unless Digest::SHA256.hexdigest(raw) == MANIFEST_SHA256

      document = JSON.parse(raw)
      mac = document.delete("signature")
      selection = proposal
      valid = mac.is_a?(String) && ActiveSupport::SecurityUtils.secure_compare(mac, signature(document)) &&
        document["schema"] == "meka.sft-release/1" && document["environment"] == Rails.env.to_s &&
        document["version"] == selection.fetch("version") && document["selection_sha256"] == PROPOSAL_SHA256 &&
        document["exercises"] == selection.fetch("exercises") &&
        document["reserved_memory_probe_units"] == selection.fetch("memory_probe").keys.sort &&
        document["admin_id"].is_a?(Integer) && document["authorization"].is_a?(String) &&
        document["authorization"].present? && document["reason"].is_a?(String) && document["reason"].present?
      raise ReviewEvidence::Invalid, "Autorisation SFT invalide" unless valid

      document
    end

    def authorized?(exercise)
      return false unless MANIFEST_SHA256 && exercise.status == "approved" && exercise.role == "LEARNING"
      unit = exercise.curriculum_unit
      return false if !unit || unit.strict_hold? || exclusion_reason(unit.code, exercise.code)

      release = release!
      decision = exercise.review_levels.fetch("approved")
      release.fetch("exercises").fetch(exercise.code) == exercise.revision &&
        decision.fetch("revision") == exercise.revision && decision.fetch("actor_id") == release.fetch("admin_id") &&
        decision.fetch("reason") == release.fetch("reason")
    rescue SystemCallError, JSON::ParserError, KeyError, TypeError, ReviewEvidence::Invalid
      false
    end
  end
end
