# frozen_string_literal: true

# Read-only checks for the two imported drafts. No import and no mutation of
# persisted exercises: each resolution operates on a new, unsaved in-memory copy.
module MekaV2
  module CtCiPilotCheck
    extend self
    CODES = %w[CT-CI-A01 CT-CI-I01].freeze
    SCOPE = "ci-v2-pilote"

    def importer
      Importer.new(subject: "CT", grade: "CI", lot: SCOPE)
    end

    def rows
      units = CurriculumUnit.where(subject: "CT", code: CODES).order(:code).to_a
      check(units.map(&:code) == CODES, "Périmètre des brouillons")
      units
    end

    def check(condition, label)
      raise "Pilote CI · #{label}" unless condition
    end

    def read(code, name)
      Sources.json(Sources.units("CT").join(code, "#{name}.json"))
    end

    def check_record(exercise, saved, label)
      reference = saved.fetch("exercise").deep_dup
      check(reference.fetch("unit") == reference.dig("source", "alignment", "unit"), "Alignement · #{label}")
      reference["unit"] = reference["source"]["alignment"]["unit"] = Document.canonical(reference.fetch("unit"))
      diff = (exercise.payload.keys | reference.keys).reject { |k| exercise.payload[k] == reference[k] }
      check(diff.empty?, "Contenu · #{label} · #{diff.join(', ')}")
      check(exercise.revision == Meka::Exercise.digest(reference), "Révision · #{label}")
      if saved.key?("probes")
        check(exercise.probes == saved["probes"], "Sondes · #{label}")
        check(exercise.speech_specs == Importer.lock_speech(saved.fetch("speech_passages")), "Scripts · #{label}")
      end
    end

    def verify!
      Sources.verify!("CT")
      pages = ReviewSources.index
      source_log = Sources.json(Sources.catalogue("CT").join("sources_ci_v2.json"))
      notes = source_log.fetch("documents").flat_map { |d| d.fetch("page_notes") }.sort_by { |n| n.fetch("review_order") }
      variants = {}
      results = rows.map do |unit|
        code = unit.code
        lesson = unit.lessons.sole
        auto = lesson.autonomy_contract
        check(unit.status == "draft" && lesson.status == "draft" && lesson.version_number == 2, "Cours · #{code}")
        check(unit.optional? == (code == CODES.last) && auto["optional"] == unit.optional?, "Caractère facultatif · #{code}")
        check(auto == read(code, "autonomy").merge(Importer::LOCKS) && auto["approved"] == false &&
          auto.dig("narration","audio_available") == false && auto.dig("narration","recordings") == 0, "Verrous · #{code}")
        check(lesson.speech_scripts.all? { |s| s["media_available"] == false }, "Audio du cours · #{code}")
        check(lesson.progressive_steps["steps"].size == 5 && lesson.worked_examples.size == 2, "Progression · #{code}")
        check(unit.error_families.count == 2 && unit.error_families.all? { |e| e.origin == "inferred" }, "Familles · #{code}")
        actual = pages.pages(unit, lessons: [lesson])
        expected = notes.select { |n| n.fetch("unit_ids").include?(code) }
        check(actual.map { |r| r.values_at(:sha, :page) } == expected.map { |r| r.values_at("sha256", "page") },
          "Ordre PDF · #{code} · #{actual.map { |r| r[:page] }.inspect}")
        actual.zip(expected).each do |page, note|
          check(page.values_at(:finding, :application) == note.values_at("finding", "application"), "Note PDF · #{code}")
        end
        references = read(code, "compiled").fetch("exercises").index_by { |r| r.dig("exercise", "code") }
        check(references.size == 6 && unit.exercises.pluck(:code).sort == references.keys.sort, "Références · #{code}")
        models = read(code, "variants").fetch("models").index_by { |r| r.fetch("reference_id") }
        tasks = references.keys.to_h do |key|
          exercise = unit.exercises.find_by!(code: key)
          check(exercise.valid? && exercise.role == "LEARNING" && exercise.version_number == 2 &&
            exercise.status == "draft" && !exercise.training_allowed && !exercise.publication_allowed &&
            exercise.review_levels == Exercise.column_defaults.fetch("review_levels"), "Brouillon · #{key}")
          check(exercise.speech_specs.all? { |s| s["media_available"] == false && s["transcript_visible"] == false },
            "Audio de l’exercice · #{key}")
          check(exercise.overrides.empty? && exercise.paired_exercise&.id != exercise.id &&
            exercise.paired_exercise&.code == auto.dig("analogues", key), "Analogue · #{key}")
          check_record(exercise, references.fetch(key), key)
          check(VisualMaterial.pilot?(exercise), "Rendu SVG · #{key}")
          check(exercise.speech_specs == Importer.lock_speech(auto.dig("speech_passages", "exercises", key)), "Texte · #{key}")
          variants[key] = models.fetch(key).fetch("versions")
          [key, exercise.id]
        end
        { unit: code, id: unit.id, lesson: lesson.id, tasks: tasks, pdf: actual.map { |ref| ref[:page] } }
      end
      ids = results.flat_map { |r| r[:tasks].values }
      check(ids.uniq.size == 12 && variants.values.all? { |versions| versions.size == 3 }, "Nombre de modèles")
      fresh = -> { Exercise.where(id: ids).includes(:lesson, :curriculum_unit).order(:id).to_a }
      original = fresh.call
      Resolver.call(original)
      check(original.none?(&:changed?), "Références non reproductibles")
      3.times do |k|
        exercises = fresh.call
        Resolver.call(exercises, variants.transform_values { |versions| { "reference_seed" => versions[k].fetch("seed") } })
        exercises.each do |e|
          check_record(e, variants.fetch(e.code)[k], "#{e.code} variante #{k + 1}")
        end
      end
      check(importer.run!(preflight: true).empty?, "L’import ne serait pas idempotent")
      { units: results, references: ids.size, variants: 36, receipt: Sources::CT_PILOT_SHA }
    end
  end
end
