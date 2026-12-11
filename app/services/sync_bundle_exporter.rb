class SyncBundleExporter
  def initialize(notion)
    @notion = notion
  end

  def as_json
    ApplicationRecord.with_connection do |connection|
      return build if connection.transaction_open?
      connection.transaction(isolation: :repeatable_read) { build }
    end
  end

  private

  def build
    bundle = {
      "schema_version" => SyncBundle::VERSION, "bundle_name" => "Parcours #{@notion.grade_level.code} · #{@notion.subject.code} · #{@notion.code}",
      "grade_code" => @notion.grade_level.code, "subject_code" => @notion.subject.code,
      "chapter_code" => @notion.chapter.code, "notion_code" => @notion.code
    }
    exercises = @notion.exercises
    datasets = @notion.dataset_versions
    models = @notion.model_versions
    duels = @notion.blind_duels
    model_codes = models.pluck(:id, :code).to_h
    sections = {
      "exercises" => exercises,
      "exercise_versions" => ExerciseVersion.where(exercise: exercises).includes(:exercise),
      "simulated_dialogues" => @notion.simulated_dialogues.includes(:exercise),
      "datasets" => datasets,
      "training_examples" => TrainingExample.where(dataset_version: datasets).includes(:dataset_version, :exercise, :simulated_dialogue, parent_example: :dataset_version),
      "training_runs" => @notion.training_runs.includes(:dataset_version),
      "model_versions" => models.includes(:training_run, :dataset_version),
      "predictions" => ModelPrediction.where(model_version: models).includes(:model_version, :exercise),
      "blind_duels" => duels,
      "blind_duel_items" => BlindDuelItem.where(blind_duel: duels).includes(:blind_duel, :exercise)
    }
    versions = @notion.curriculum_unit_versions
    sections["curriculum_unit_versions"] = versions if versions.exists?
    sections.each do |section, records|
      bundle[section] = records.reorder(:id).map do |record|
        refs = case section
               when "exercise_versions", "simulated_dialogues"
                 { exercise_code: record.exercise&.code }
               when "datasets"
                 available = record.training_examples.group(:split).count
                 { examples_complete: record.train_count == available.fetch("train", 0) && record.val_count == available.fetch("val", 0) }
               when "training_examples"
                 { dataset_code: record.dataset_version.code, simulated_dialogue_code: record.simulated_dialogue&.code,
                   exercise_code: record.exercise&.code, parent_dataset_code: record.parent_example&.dataset_version&.code,
                   parent_example_code: record.parent_example&.code }
               when "training_runs"
                 { dataset_code: record.dataset_version&.code }
               when "model_versions"
                 { dataset_code: record.dataset_version&.code, training_run_code: record.training_run&.code }
               when "predictions"
                 { model_code: record.model_version.code, exercise_code: record.exercise&.code }
               when "blind_duels"
                 { model_codes: record.model_version_ids.map { |id| model_codes.fetch(id) } }
               when "blind_duel_items"
                 mapping = record.sealed_mapping.transform_values do |model|
                   model_codes.fetch(model) { @notion.model_versions.find_by!(code: model).code }
                 end
                 { blind_duel_code: record.blind_duel.code, exercise_code: record.exercise&.code, sealed_mapping: mapping }
               else {}
               end
        record.attributes.slice(*SyncBundle::FIELDS.fetch(section)).merge(refs.stringify_keys)
      end
    end
    bundle.as_json
  end
end
