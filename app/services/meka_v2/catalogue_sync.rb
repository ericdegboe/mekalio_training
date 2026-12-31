# frozen_string_literal: true

module MekaV2
  # Advance existing imports only. Never create or delete a teaching record,
  # never revise pupil history, and never authorize a review or training.
  class CatalogueSync
    class Conflict < StandardError; end
    Plan = Data.define(:unit, :lesson, :group, :errors, :items, :receipt, :steps, :snapshot)
    Step = Data.define(:edition, :previous, :projection, :changes)

    def preview
      ApplicationRecord.while_preventing_writes { run }
    end

    def apply!(actor:, expected_sha256:)
      write!(actor:, expected_sha256:, suspend: false)
    end

    # Separate opt-in action. A sync token cannot suspend an authorization.
    def suspend!(actor:, expected_sha256:)
      write!(actor:, expected_sha256:, suspend: true)
    end

    private

    def write!(actor:, expected_sha256:, suspend:)
      ApplicationRecord.transaction(requires_new: true) do
        connection = ApplicationRecord.connection
        check_database!(connection)
        connection.execute("SELECT pg_advisory_xact_lock(20261221)")
        unless actor.is_a?(User) && actor.persisted? && User.lock.find_by(id: actor.id)&.can_write_admin?
          raise ArgumentError, "Administrateur actif requis"
        end
        run(actor:, expected_sha256:, suspend:)
      end
    end

    def check_database!(connection)
      db = connection.current_database
      ok = Rails.env.local? && db == "meka_v2_#{Rails.env}"
      ok ||= Rails.env.production? && db.present? && db == ENV["MEKA_SYNC_DATABASE"]
      raise Conflict, "Base hors périmètre" unless ok && connection.adapter_name == "PostgreSQL"
    end

    def run(actor: nil, expected_sha256: nil, suspend: false)
      check_database!(ApplicationRecord.connection)
      @writing = actor.present?
      @compiler = Importer.new
      @evidence = nil
      Sources::NAMES.each_key { |subject| Sources.verify!(subject) }
      receipts = scope(ImportBatch.order(:id)).to_a
      raise Conflict, "Aucun import à synchroniser" if receipts.empty?
      codes = receipts.map { |row| row.bundle_name.split("/").last }
      raise Conflict, "Reçus dupliqués ou incomplets" unless codes.uniq.size == codes.size &&
        codes.sort == scope(Lesson.order(:id)).preload(:curriculum_unit).map { |l| l.curriculum_unit.code }.sort

      plans = receipts.filter_map { |row| build(row) }
      state = [ApplicationRecord.connection.current_database, CatalogueEditions::PIN, Sources::MANIFESTS,
        receipts.map { |r| [r.id, r.bundle_name, r.manifest_sha256, r.counts] }, plans.map(&:snapshot)]
      pin = Meka::Exercise.digest(state)
      blocked = plans.flat_map do |plan|
        plan.items.filter_map do |ex|
          [ex, plan.steps.first.edition] if ex.training_allowed? &&
            plan.steps.any? { |step| step.changes.fetch(ex.code).fetch("changed") }
        end
      end
      impacted = blocked.map { |ex, _| ex.code }.sort
      suspension = Meka::Exercise.digest(["suspend-sft-v1", pin, impacted]) if blocked.any?
      if suspend
        raise Conflict, "Suspension non confirmée ou périmée" unless actor && suspension && suspension == expected_sha256
        blocked.each do |ex, transition|
          ex.suspend_catalogue_training!(@evidence.previous_entries.fetch(ex.code), transition, actor, suspension)
        end
        return { suspended: impacted, updated: 0, sha256: suspension }
      end
      if actor
        raise Conflict, "Aperçu non confirmé ou périmé" unless pin == expected_sha256
        raise Conflict, "Suspendre séparément les autorisations SFT concernées · #{impacted.join(', ')}" if blocked.any?
        plans.each { |plan| commit!(plan, actor) }
        plans.map { |p| p.unit.subject }.uniq.each { |subject| Sources.verify!(subject) }
      end
      details = plans.to_h do |plan|
        [plan.unit.code, plan.steps.map do |step|
          { edition: step.edition.edition, version: step.edition.version,
            revisions: step.changes.select { |_, v| v["changed"] }.keys,
            variants_only: step.changes.select { |_, v| v["variants_changed"] && v["rails_before"] == v["rails_after"] }.keys,
            retained: step.changes.reject { |_, v| v["changed"] }.keys }
        end]
      end
      { applied: @writing, sha256: pin, inspected: receipts.size, updated: details.size, units: details,
        sft_to_suspend: impacted, suspension_sha256: suspension }
    end

    def scope(relation)
      @writing ? relation.lock : relation
    end

    def build(receipt)
      subject, lot, code, extra = receipt.bundle_name.split("/", 4)
      conflict!(code, "reçu") unless extra.nil? && subject == receipt.subject && receipt.status == "completed" &&
        receipt.tree_sha256 == Sources::TREES.fetch(subject) && receipt.role == "LEARNING" && receipt.counts["exercises"] == 6
      history = CatalogueEditions.for_unit(code)
      stamp = Sources.stamp(subject, code)
      folder = Sources.units(subject, code.split("-")[1]).join(code)
      if receipt.manifest_sha256 == stamp
        { "pedagogy" => :pedagogy_sha256, "autonomy" => :autonomy_sha256, "templates" => :template_batch_sha256,
          "v2_batch" => :v2_batch_sha256 }.each do |file, key|
          conflict!(code, file) unless receipt[key] == Sources.sha(folder.join("#{file}.json"))
        end
        return if history.empty?
        remaining = []
      else
        index = history.index { |e| e.previous == receipt.manifest_sha256 }
        conflict!(code, "ancêtre non reconnu") unless index
        remaining = history.drop(index)
      end

      unit = scope(CurriculumUnit.where(subject:, code:)).sole
      lesson = scope(unit.lessons).sole
      errors = scope(unit.error_families.order(:id)).index_by(&:code)
      items = scope(unit.exercises.order(:id)).to_a
      group = scope(LineageGroup.where(id: items.map(&:lineage_group_id).uniq)).sole
      conflict!(code, "périmètre local") unless items.size == 6 && errors.size == unit.error_families.count &&
        unit.status == "draft" && lesson.status == "draft" && items.all? { |ex| ex.lesson_id == lesson.id &&
          ex.lineage_group_id == group.id && ex.role == "LEARNING" && !ex.publication_allowed? }
      target = @compiler.project(unit, folder, lot)
      previous = remaining.map { |event| CatalogueEditions.previous_projection(@compiler, unit, lot, event) }
      baseline = previous.first || target
      check_projection!(unit, lesson, errors, group, items, receipt, baseline)
      verify_reviews!(items, remaining.first)
      return if remaining.empty?

      conflict!(code, "exercice archivé") if items.any? { |ex| ex.status == "archived" }
      steps = remaining.each_with_index.map do |edition, i|
        original, data = previous.fetch(i), previous[i + 1] || target
        conflict!(code, "identité ou banques modifiées") unless data.group == original.group &&
          data.batch.values_at(:bundle_name, :tree_sha256, :registry_sha256, :variable_bank_sha256) ==
            original.batch.values_at(:bundle_name, :tree_sha256, :registry_sha256, :variable_bank_sha256) &&
          data.lesson[:code] == original.lesson[:code] && data.lesson[:version_number] == edition.version &&
          data.errors.map { |e| e[:code] }.sort == errors.keys.sort &&
          data.exercises.pluck(:code).sort == items.pluck(:code).sort
        old = original.exercises.index_by { |row| row.fetch(:code) }
        changes = data.exercises.to_h do |row|
          key = row.fetch(:code)
          was = old.fetch(key)
          variants = CatalogueEditions.variants_at(edition).fetch(key)
          [key, variants.merge("rails_before" => was[:revision], "source_before" => was[:provenance].fetch("revision"),
            "rails_after" => row[:revision], "source_after" => row[:provenance].fetch("revision"),
            "changed" => was[:revision] != row[:revision] || variants.fetch("variants_changed"))]
        end
        Step.new(edition, original, data, changes)
      end
      snapshot = [unit, lesson, group, receipt, *items, *errors.values].map do |row|
        [row.class.name, row.id, row.attributes.except("created_at", "updated_at", "imported_at")]
      end
      Plan.new(unit, lesson, group, errors, items, receipt, steps, Meka::Exercise.digest(snapshot))
    end

    def check_projection!(unit, lesson, errors, group, items, receipt, data)
      assert_row!(unit, data.unit)
      assert_row!(lesson, data.lesson)
      assert_row!(group, data.group)
      assert_row!(receipt, data.batch.except(:counts))
      conflict!(unit.code, "compteurs") unless receipt.counts.except("reconciliation") == data.batch[:counts].deep_stringify_keys
      conflict!(unit.code, "familles") unless errors.keys.sort == data.errors.pluck(:code).sort
      data.errors.each { |row| assert_row!(errors.fetch(row[:code]), row) }
      exercises = data.exercises.index_by { |row| row.fetch(:code) }
      conflict!(unit.code, "codes locaux") unless exercises.keys.sort == items.pluck(:code).sort
      items.each { |item| assert_row!(item, exercises.fetch(item.code)) }
    end

    def assert_row!(record, expected)
      values = expected.deep_stringify_keys
      changed = values.keys.select { |key| record[key] != values[key] }
      conflict!(record.try(:code) || record.id, "#{record.class} · #{changed.join(', ')}") if changed.any?
    end

    def verify_reviews!(items, transition)
      items.each do |item|
        entry = if item.review_levels["receipt"]
          @evidence ||= ReviewEvidence.new
          (transition ? @evidence.previous_entries : @evidence.entries).fetch(item.code)
        end
        CatalogueReview.verify!(item, entry, before_edition: transition)
      end
    end

    def commit!(plan, actor)
      plan.steps.each do |step|
        data = step.projection
        trace = plan.receipt.counts.fetch("reconciliation", []).deep_dup
        evidence = {}
        plan.items.each do |ex|
          evidence[ex.code] = step.changes.fetch(ex.code).merge("id" => ex.id,
            "previous_sha256" => ex.review_levels.dig("receipt", "sha256") || plan.receipt.manifest_sha256,
            "previous_status" => ex.status, "previous_review" => ex.review_levels,
            "previous_training_allowed" => ex.training_allowed?)
        end
        trace << { "edition" => step.edition.edition, "version" => step.edition.version, "actor_id" => actor.id,
          "at" => Time.current.iso8601(6), "previous_sha256" => plan.receipt.manifest_sha256,
          "lesson_before" => plan.lesson.content_sha256, "lesson_after" => data.lesson[:content_sha256],
          "manifest_sha256" => data.batch[:manifest_sha256], "exercises" => evidence }
        plan.unit.update!(data.unit) if data.unit.any?
        plan.lesson.update!(data.lesson)
        data.errors.each { |row| plan.errors.fetch(row[:code]).update!(row) }
        by_code = data.exercises.index_by { |row| row[:code] }
        plan.items.each do |ex|
          ex.save_sealed_edition!(by_code.fetch(ex.code), step.edition)
          prior = evidence.fetch(ex.code)
          if prior["changed"]
            conflict!(ex.code, "validation résiduelle") unless ex.status == "draft" && !ex.training_allowed? &&
              ex.review_levels == Exercise.column_defaults.fetch("review_levels")
          else
            conflict!(ex.code, "décision altérée") unless ex.status == prior["previous_status"] &&
              ex.review_levels == prior["previous_review"] && ex.training_allowed? == prior["previous_training_allowed"]
          end
        end
        plan.receipt.update!(data.batch.merge(imported_at: Time.current, imported_by: actor,
          counts: data.batch[:counts].merge("reconciliation" => trace)))
        check_projection!(plan.unit, plan.lesson, plan.errors, plan.group, plan.items, plan.receipt, data)
      end
      verify_reviews!(plan.items, nil)
    end

    def conflict!(code, reason)
      raise Conflict, "Synchronisation refusée · #{code} · #{reason}"
    end
  end
end
