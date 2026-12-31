# frozen_string_literal: true

require "open3"

module MekaV2
  # A signed file is a proposal until its digest is pinned in TrainingPolicy.
  # Approval and the training flag are committed together, after a second check.
  class SftRelease
    Policy = TrainingPolicy
    Invalid = ReviewEvidence::Invalid
    QUOTAS = { "MATH/ouvert" => 3, "MATH/qcm_2" => 2, "READ" => 3, "CT/qcm_3_4" => 2 }.freeze

    def preview
      ApplicationRecord.while_preventing_writes do
        release = Policy.release! if Exercise.where(training_allowed: true).exists?
        check = inspect_selection(lock: false, active: release.present?)
        raise Invalid, "Projection SFT modifiée" if release && release.fetch("check") != check
        check
      end
    end

    def prepare!(actor:, selection_sha256:, reason:, authorization:)
      unless selection_sha256 == Policy::PROPOSAL_SHA256 && [reason, authorization].all? { |s| s.is_a?(String) && s.strip.present? }
        raise ArgumentError, "Empreinte de sélection, motif et accord écrit requis"
      end
      raise Invalid, "Une autorisation est déjà épinglée" if Policy::MANIFEST_SHA256
      document = ApplicationRecord.transaction(requires_new: true) do
        CatalogueReview.lock_admin!(actor)
        check = inspect_selection(lock: true)
        { "schema" => "meka.sft-release/1", "version" => @selection.fetch("version"), "environment" => Rails.env.to_s,
          "admin_id" => actor.id, "authorization" => authorization.strip, "reason" => reason.strip,
          "issued_at" => Time.current.iso8601, "selection_sha256" => selection_sha256, "check" => check,
          "exercises" => @selection.fetch("exercises"), "reserved_memory_probe_units" => @reserve.keys.sort }
      end
      document["signature"] = Policy.signature(document)
      raw = JSON.pretty_generate(document) + "\n"
      File.open(Policy::MANIFEST, File::WRONLY | File::CREAT | File::EXCL, 0o600) { |file| file.write(raw) }
      Digest::SHA256.hexdigest(raw)
    end

    def activate!(actor:, manifest_sha256:)
      ApplicationRecord.transaction(requires_new: true) do
        CatalogueReview.lock_admin!(actor)
        release = Policy.release!
        unless actor.id == release.fetch("admin_id") && manifest_sha256 == Policy::MANIFEST_SHA256
          raise Invalid, "Administrateur ou confirmation du manifeste incorrect"
        end
        check = inspect_selection(lock: true)
        raise Invalid, "Projection SFT modifiée" unless release.fetch("check") == check

        @pilots.each do |exercise|
          CatalogueReview.decide!(exercise, status: "approved", actor: actor, reason: release.fetch("reason"),
            revision: release.fetch("exercises").fetch(exercise.code), evidence: @proofs)
          exercise.training_allowed = true
          exercise.save_catalogue_review!(@proofs.entries.fetch(exercise.code))
        end
        unless Exercise.where(training_allowed: true).pluck(:code, :revision).to_h == release.fetch("exercises")
          raise Invalid, "Autorisations hors sélection"
        end
        PrimaryCatalogue.verify!(evidence: @proofs)
        check
      end
    end

    private

    def inspect_selection(lock:, active: false)
      @selection = Policy.proposal
      @reserve = @selection.fetch("memory_probe")
      revisions = @selection.fetch("exercises")
      raise Invalid, "Lot non conforme" unless revisions.size == 60 && @reserve.size == 18 &&
        Digest::SHA256.file(Rails.root.parent.join("docs/MEKA-V2-PIPELINE-SFT-SPEC.md")).hexdigest == @selection.fetch("spec_sha256")
      @proofs = ReviewEvidence.new
      scope = Exercise.preload(:lesson, curriculum_unit: [:grade_level, :error_families]).order(:code)
      scope = scope.lock if lock
      selected = scope.where(code: revisions.keys + @reserve.values.pluck("exercise_code")).to_a
      raise Invalid, "Références absentes ou communes" unless selected.size == 78 &&
        selected.map(&:curriculum_unit_id).uniq.size == 78 && selected.map(&:lineage_group_id).uniq.size == 78

      @pilots, probes = selected.partition { |e| revisions.key?(e.code) }
      authorized = Exercise.where(training_allowed: true).pluck(:code, :revision).to_h
      raise Invalid, "Une autorisation existe déjà" if !active && authorized.any?
      raise Invalid, "Autorisations hors sélection" if active && authorized != revisions
      selected.each do |exercise|
        unit = exercise.curriculum_unit
        expected = revisions[exercise.code] || @reserve.fetch(unit.code, {})["revision"]
        expected_status = active && revisions.key?(exercise.code) ? "approved" : "reviewed"
        unless exercise.status == expected_status && exercise.role == "LEARNING" && !exercise.publication_allowed? &&
            !unit.strict_hold? && !Policy.exclusions.include?(unit.code) &&
            !@selection.fetch("excluded_for_overlap").include?(exercise.code) && exercise.revision == expected &&
            exercise.revision == Meka::Exercise.digest(exercise.payload)
          raise Invalid, "Exercice non conforme · #{exercise.code}"
        end
        CatalogueReview.verify!(exercise, @proofs.entries.fetch(exercise.code))
        @proofs.verify_answers!(exercise)
      end
      validate_strata!(probes)
      PrimaryCatalogue.verify!(evidence: @proofs)
      projection_check
    end

    def validate_strata!(probes)
      raise Invalid, "Réserve incohérente" unless probes.all? { |e| @reserve.dig(e.curriculum_unit.code, "exercise_code") == e.code }
      by_grade = @pilots.group_by { |e| e.curriculum_unit.grade_level_id }
      reserved = probes.group_by { |e| e.curriculum_unit.grade_level_id }
      GradeLevel.pluck(:id).each do |grade|
        rows = by_grade.fetch(grade, [])
        groups = rows.map { |e| e.curriculum_unit.subject == "READ" ? "READ" : "#{e.curriculum_unit.subject}/#{format_of(e)}" }
        unless groups.tally == QUOTAS && rows.any? { |e| format_of(e) == "ouvert" && e.payload.dig("interaction", "fields").many? } &&
            reserved.fetch(grade, []).map { |e| e.curriculum_unit.subject }.sort == %w[CT MATH READ]
          raise Invalid, "Répartition du pilote ou de la sonde incorrecte"
        end
      end
    end

    def format_of(exercise)
      Pupil::Task.new(exercise).answer_format.delete_suffix("_maths")
    end

    # Pass the exact transactional rows to the existing offline verifier. No
    # exports, model calls or out-of-transaction reads of the exercise data.
    def projection_check
      graph = KnowledgeGraph.new
      rows = @pilots.map do |exercise|
        unit = exercise.curriculum_unit
        grade = unit.grade_level
        exercise.attributes.slice("status", "revision", "training_allowed", "payload", "speech_specs").merge(
          exercise_code: exercise.code, rails_format: format_of(exercise), unit_code: unit.code,
          unit_title: unit.title, unit_objective: unit.objective, grade: grade.code, age_min: grade.age_min, age_max: grade.age_max,
          subject: unit.subject, domain: unit.domain, channel_policy: unit.channel_policy,
          lesson: exercise.lesson.attributes.slice("classroom_method", "representations"),
          error_families: unit.error_families.sort_by(&:code).map { |f| f.attributes.slice("code", "pattern", "action", "strategy") })
      end
      data = { exercises: rows, relations: graph.relations, bridges: graph.bridges,
        unit_titles: graph.nodes.except(*Policy.exclusions, *@reserve.keys).transform_values { |node| node.fetch(:title).strip },
        excluded_units: Policy.exclusions.to_a.sort, reserved_memory_probe_units: @reserve.keys.sort }
      out, err, status = Open3.capture3("python3", "-B", Rails.root.join("script/check_sft_pilot.py").to_s,
        stdin_data: JSON.generate(data))
      raise Invalid, "Vérification SFT refusée · #{err.lines.last.to_s.strip}" unless status.success?
      JSON.parse(out)
    end
  end
end
