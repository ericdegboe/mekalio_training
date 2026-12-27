# frozen_string_literal: true

# Targeted local migration of two drafts. All checks below run inside the same
# transaction as the change. The default mode only inspects the existing data.
require_relative "ct_ci_pilot_check"

module MekaV2
  module CtCiPilot
    extend self
    Checks = CtCiPilotCheck

    def digest_rows(scope)
      # Only counts and digests leave PostgreSQL. No pedagogical probe is run.
      sql = <<~SQL
        SELECT count(*) AS n,
          encode(sha256(convert_to(coalesce(string_agg(
            encode(sha256(convert_to(to_jsonb(r)::text, 'UTF8')), 'hex'), '' ORDER BY r.id
          ), ''), 'UTF8')), 'hex') AS sha
        FROM (#{scope.to_sql}) AS r
      SQL
      ApplicationRecord.connection.select_one(sql).values_at("n", "sha")
    end

    def protected_data
      ct = CurriculumUnit.where(subject: "CT")
      other = ct.where.not(code: Checks::CODES).select(:id)
      exercises = Exercise.where(curriculum_unit_id: other)
      units = Checks.rows
      old_receipts = ImportBatch.where(subject: "CT").where.not(manifest_sha256: Sources::CT_PILOT_SHA)
      tables = {
        tree: CurriculumTree.where(subject: "CT"), nodes: ct,
        edges: UnitRelation.where(curriculum_tree_id: ct.select(:curriculum_tree_id)),
        lessons: Lesson.where(curriculum_unit_id: other), exercises: exercises,
        errors: ErrorFamily.where(curriculum_unit_id: other),
        lineages: LineageGroup.where(id: exercises.select(:lineage_group_id)),
        banks: VariableBank.where(subject: "CT"), receipts: old_receipts
      }.transform_values { |scope| digest_rows(scope) }
      fingerprint = units.map do |unit|
        [unit.code, unit.id, unit.lessons.order(:id).pluck(:code, :id),
          unit.exercises.order(:id).pluck(:code, :id, :lesson_id, :lineage_group_id),
          unit.error_families.order(:id).pluck(:code, :id)]
      end
      Checks.check(ct.count == 81 && other.count == 79, "Arbre initial incomplet")
      Checks.check(units.all? { |u| u.lessons.size == 1 && u.exercises.size == 6 && u.error_families.size == 2 }, "Brouillons incomplets")
      Checks.check(!exercises.where(lineage_group_id: units.flat_map { |u| u.exercises.pluck(:lineage_group_id) }).exists?,
        "Lignée partagée hors pilote")
      { hash: Digest::SHA256.hexdigest([tables, fingerprint].to_json), outside: other.count,
        fixed: tables.transform_values(&:first) }
    end

    def run(mode)
      db = ApplicationRecord.connection
      Checks.check(Rails.env.development? && db.current_database == "meka_v2_development", "Base de développement requise")
      Checks.check(%w[--preflight --apply --check].include?(mode), "Mode inattendu")
      ApplicationRecord.transaction(isolation: :repeatable_read) do
        db.execute("SELECT pg_advisory_xact_lock(20261221)")
        before = protected_data
        plans = Checks.importer.run!(preflight: true)
        expected = Checks::CODES.index_with { :refresh }
        Checks.check(plans == expected || plans.empty?, "Actualisation partielle")
        result = { database: db.current_database, mode: mode, planned: plans, protected: before }
        if mode == "--apply" && plans.present?
          Checks.importer.run!
          result[:refreshed] = plans.keys
        end
        if mode != "--preflight"
          Checks.check(plans.empty? || mode == "--apply", "Import non effectué")
          result[:verification] = Checks.verify!
          receipts = ImportBatch.where(subject: "CT", status: "completed", manifest_sha256: Sources::CT_PILOT_SHA)
          Checks.check(receipts.order(:bundle_name).pluck(:bundle_name) == Checks::CODES.map { |code| "CT/2C-CI-1b/#{code}" },
            "Reçus différents des deux unités")
          result[:receipts] = receipts.order(:id).ids
        end
        Checks.check(before == protected_data, "Données hors pilote ou identifiants modifiés")
        result
      end
    end
  end
end

unless ARGV.length.between?(2, 3) && ARGV.first(2) == ["--scope", MekaV2::CtCiPilotCheck::SCOPE]
  abort "Utiliser --scope ci-v2-pilote [--preflight | --apply | --check]"
end
puts JSON.generate(MekaV2::CtCiPilot.run(ARGV[2] || "--preflight"))
