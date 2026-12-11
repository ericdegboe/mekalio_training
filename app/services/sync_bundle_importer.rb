require "digest"
require "set"

class SyncBundleImporter
  class InvalidBundle < ArgumentError
    attr_accessor :receipt
  end

  HEADER_KEYS = %w[bundle_name summary schema_version grade_code subject_code chapter_code notion_code].freeze

  def self.from_json!(raw, user:, source:)
    payload = JSON.parse(raw)
    new(payload: payload, user: user, source: source, raw_json: raw).run!
  rescue JSON::ParserError
    importer = new(payload: nil, user: user, source: source, raw_json: raw)
    raise importer.rejection("JSON illisible.", status: "invalid_json")
  end

  def initialize(payload:, user:, source: "api_sync", raw_json: nil)
    @payload = payload
    @user = user
    @source = source
    @digest = Digest::SHA256.hexdigest(raw_json || payload.to_json)
    @counts = {}
    @dataset_rows = {}
    @exercises = []
    @example_parents = []
  end

  def run!
    check_keys!(@payload, SyncBundle::FIELDS.keys + HEADER_KEYS)
    unless [1, SyncBundle::VERSION].include?(@payload.fetch("schema_version", 1))
      raise InvalidBundle, "Version du format de lot inconnue."
    end
    ApplicationRecord.transaction do
      @notion = bundle_notion!
      @notion.lock!
      existing = ImportBatch.find_by(payload_sha256: @digest, sync_version: SyncBundle::VERSION, status: "completed", source: %w[api_sync web_upload])
      next existing if existing

      SyncBundle::FIELDS.each_key do |section|
        next unless @payload.key?(section)
        rows = @payload.fetch(section)
        fail_bundle!("un tableau est attendu", section) unless rows.is_a?(Array)
        import_section!(section, rows)
      end
      raise InvalidBundle, "Le lot ne contient aucun enregistrement." unless @counts.values.sum.positive?
      link_example_parents!
      check_dataset_counts!
      save_missing_versions!
      create_receipt!("completed", @payload["summary"].presence || "Import JSON synchronisé pour #{@notion.code}.")
    end
  rescue InvalidBundle, ActiveRecord::RecordNotFound, ActiveRecord::RecordInvalid, ActiveRecord::SoleRecordExceeded => e
    raise rejection(e.message)
  end

  def rejection(message, status: "failed")
    error = InvalidBundle.new(message.truncate(500))
    error.receipt = create_receipt!(status, error.message)
    error
  end

  private

  def bundle_notion!
    rows = @payload["curriculum_unit_versions"]
    return SyncBundle.notion!(@payload) unless rows.present?

    unit = CiCurriculumImporter::UNITS.find { |entry| entry[:code] == @payload["notion_code"] }
    unless unit && @payload["grade_code"] == "CI" && @payload["subject_code"] == unit[:subject] && @payload["chapter_code"] == unit[:chapter]
      raise InvalidBundle, "Le niveau, la matière, le chapitre et le code doivent correspondre à l’unité du programme CI."
    end
    unless rows.is_a?(Array) && rows.first.is_a?(Hash) && rows.first["title"].is_a?(String) && rows.first["title"].present?
      raise InvalidBundle, "La première version doit comporter le titre de l’unité."
    end
    grade = GradeLevel.lock.find_by!(code: "CI")
    CiCurriculumImporter.notion_for!(code: unit[:code], title: rows.first["title"], grade: grade)
  end

  def create_receipt!(status, summary)
    complete = status == "completed"
    payload = @payload.is_a?(Hash) ? @payload : {}
    sections = payload.except(*HEADER_KEYS).to_h do |key, value|
      sent = value.is_a?(Array) ? value.size : 1
      stored = complete ? @counts.fetch(key, 0) : 0
      [key.truncate(100), { sent: sent, stored: stored, rejected: sent - stored }]
    end
    report = { sections: sections, first_record: (complete ? @first_record : nil) }
    ImportBatch.create!(user: @user, source: @source, bundle_name: payload["bundle_name"].to_s.truncate(200).presence || "Sync #{@notion&.code}".strip,
      payload_sha256: @digest, sync_version: SyncBundle::VERSION, status: status, counts: complete ? @counts : {},
      sync_report: report, log_summary: summary, imported_at: Time.current)
  end

  def import_section!(section, rows)
    @section = section
    seen = Set.new
    rows.each_with_index do |row, index|
      begin
        check_keys!(row, SyncBundle::FIELDS.fetch(section) + SyncBundle::REFERENCES.fetch(section, []))
        record = send("import_#{section}!", row)
        fail_bundle!("clé en double") unless seen.add?(record.id)
      rescue InvalidBundle, KeyError, ActiveRecord::RecordInvalid, ActiveRecord::RecordNotFound => e
        fail_bundle!(e.message, "#{section}[#{index + 1}]")
      end
    end
    @counts[section] = seen.size
  end

  def fail_bundle!(message, path = nil)
    raise InvalidBundle, [path, message].compact.join(" · ")
  end

  def check_keys!(row, allowed)
    fail_bundle!("un objet JSON est attendu") unless row.is_a?(Hash)
    unexpected = row.keys - allowed
    fail_bundle!("champ(s) inconnu(s) : #{unexpected.join(', ')}") if unexpected.any?
  end

  def required(row, key)
    value = row.fetch(key)
    fail_bundle!("champ #{key} vide") if value.blank?
    value
  end

  def assign(record, row)
    values = row.slice(*SyncBundle::FIELDS.fetch(@section))
    values.each do |key, value|
      column = record.class.columns_hash.fetch(key)
      next if value.nil? && column.null
      valid = case column.type
              when :jsonb
                default = record.class.column_defaults[key]
                default.is_a?(Array) ? value.is_a?(Array) : value.is_a?(Hash)
              when :integer then value.is_a?(Integer)
              when :boolean then value == true || value == false
              when :datetime then value.is_a?(String) && record.class.type_for_attribute(key).cast(value).present?
              when :decimal then value.is_a?(Numeric) || (value.is_a?(String) && Float(value, exception: false))
              else value.is_a?(String)
              end
      fail_bundle!("valeur invalide pour #{key}") unless valid
    end
    record.assign_attributes(values)
  end

  def optional_link(record, row, field, scope, association)
    return unless row.key?(field)
    code = row[field]
    linked = scope.find_by!(code: code) unless code.nil?
    record.public_send("#{association}=", linked)
  end

  def entity(scope, row)
    scope.lock.find_or_initialize_by(code: required(row, "code"))
  end

  def save(record, row)
    assign(record, row)
    record.save!
    record
  end

  def import_curriculum_unit_versions!(row)
    number = row["version_number"]
    unless number.is_a?(Integer) && number.positive?
      fail_bundle!("le numéro de version doit être un entier positif")
    end
    %w[title course exercises assessment].each do |field|
      fail_bundle!("document ou titre manquant (#{field})") unless row[field].is_a?(String) && row[field].present?
    end
    digest = CurriculumUnitVersion.digest(*row.values_at("course", "exercises", "assessment"))
    fail_bundle!("empreinte des documents incorrecte") unless row["content_sha256"] == digest
    fail_bundle!("statut de relecture inconnu") unless row["status"] == "to_review"
    version = @notion.curriculum_unit_versions.find_or_initialize_by(version_number: number)
    if version.persisted?
      fields = SyncBundle::FIELDS.fetch(@section)
      fail_bundle!("la version #{number} existe avec un autre contenu") unless version.attributes.slice(*fields) == row
    else
      save(version, row)
    end
    @first_record ||= { kind: "curriculum_unit", id: @notion.id }
    version
  end

  def import_exercises!(row)
    exercise = entity(@notion.exercises, row)
    assign(exercise, row)
    if (version = exercise.exercise_versions.find_by(version_number: exercise.current_version_number))
      if %w[prompt_text expected_answer scene_key].any? { |key| exercise[key] != version[key] }
        fail_bundle!("le contenu a changé ; utilise un nouveau numéro de version pour #{exercise.code}")
      end
    end
    exercise.save!
    @exercises << exercise
    @first_record ||= { kind: "exercise", code: exercise.code, id: exercise.id }
    exercise
  end

  def import_exercise_versions!(row)
    exercise = @notion.exercises.find_by!(code: required(row, "exercise_code"))
    version = exercise.exercise_versions.find_or_initialize_by(version_number: required(row, "version_number"))
    version.verdict = "draft" if version.new_record?
    assign(version, row)
    fail_bundle!("une version existante a un contenu différent") if version.persisted? && (version.changes.keys & %w[prompt_text expected_answer scene_key]).any?
    if exercise.current_version_number == version.version_number
      fail_bundle!("version courante différente de la fiche #{exercise.code}") if %w[prompt_text expected_answer scene_key].any? { |key| exercise[key] != version[key] }
    end
    version.save!
    version
  end

  def save_missing_versions!
    @exercises.each do |exercise|
      exercise.exercise_versions.find_or_create_by!(version_number: exercise.current_version_number) do |version|
        version.assign_attributes(exercise.attributes.slice("prompt_text", "expected_answer", "scene_key"))
        version.verdict = "unreviewed"
      end
    end
  end

  def import_simulated_dialogues!(row)
    record = entity(@notion.simulated_dialogues, row)
    record.teacher_isolation_verified = false if record.new_record?
    optional_link(record, row, "exercise_code", @notion.exercises, :exercise)
    save(record, row)
  end

  def import_datasets!(row)
    dataset = entity(@notion.dataset_versions, row)
    was_new = dataset.new_record?
    dataset.name ||= dataset.code
    save(dataset, row)
    @dataset_rows[dataset.id] = [dataset, row, was_new]
    if row.key?("examples_complete")
      fail_bundle!("examples_complete doit être un booléen") unless [true, false].include?(row["examples_complete"])
    end
    if row.key?("source_teacher_review_ids")
      ids = row.fetch("source_teacher_review_ids")
      fail_bundle!("source_teacher_review_ids doit contenir des entiers uniques") unless ids.is_a?(Array) && ids.all?(Integer) && ids.uniq == ids
      # Before multi-notion missions, each review belonged to the mission's single notion.
      reviews = TeacherReview.authentic.submitted.joins(:mission).where(id: ids)
        .where("COALESCE(teacher_reviews.reviewed_content->>'notion_id', missions.notion_id::text) = ?", @notion.id.to_s)
        .lock("FOR UPDATE OF teacher_reviews").to_a
      fail_bundle!("avis source absent, non soumis ou déjà rattaché à un autre dataset") unless reviews.size == ids.size && reviews.all? { |r| r.exported_to_dataset_id.nil? || r.exported_to_dataset_id == dataset.id }
      reviews.each { |review| review.update!(exported_to_dataset: dataset) }
    end
    dataset
  end

  def import_training_examples!(row)
    dataset = @notion.dataset_versions.find_by!(code: required(row, "dataset_code"))
    @dataset_rows[dataset.id] ||= [dataset, {}, false]
    record = entity(dataset.training_examples, row)
    if record.new_record?
      record.provenance = "unspecified"
      record.review_status = "unreviewed"
    end
    optional_link(record, row, "exercise_code", @notion.exercises, :exercise)
    optional_link(record, row, "simulated_dialogue_code", @notion.simulated_dialogues, :simulated_dialogue)
    assign(record, row)
    fail_bundle!("split doit être train ou val") unless %w[train val].include?(record.split)
    if record.user_prompt.blank? || (record.target_raw.blank? && record.target_message_enfant.blank?)
      fail_bundle!("un prompt et une réponse cible sont nécessaires")
    end
    record.save!
    @example_parents << [record, row] if row.key?("parent_example_code") || row.key?("parent_dataset_code")
    record
  end

  def link_example_parents!
    @example_parents.each do |example, row|
      parent = if row["parent_example_code"].present?
                 dataset = @notion.dataset_versions.find_by!(code: row["parent_dataset_code"] || example.dataset_version.code)
                 dataset.training_examples.find_by!(code: row["parent_example_code"])
               elsif row["parent_dataset_code"].present?
                 fail_bundle!("parent_example_code manquant pour #{example.code}")
               end
      fail_bundle!("un exemple ne peut pas être son propre parent") if parent == example
      example.update!(parent_example: parent)
    end
  end

  def check_dataset_counts!
    @dataset_rows.each_value do |dataset, row, was_new|
      counts = dataset.training_examples.group(:split).count
      %w[train val].each do |split|
        total = counts.fetch(split, 0)
        key = "#{split}_count"
        if was_new && !row.key?(key)
          dataset[key] = total
          next
        end
        declared = dataset[key]
        if declared.negative? || total > declared || (row["examples_complete"] && total != declared)
          fail_bundle!("#{dataset.code} · #{split} : #{declared} exemple(s) annoncé(s), #{total} présent(s)")
        end
      end
      dataset.save! if dataset.changed?
    end
  end

  def import_training_runs!(row)
    record = entity(@notion.training_runs, row)
    record.title ||= record.code
    record.base_model ||= "unknown"
    optional_link(record, row, "dataset_code", @notion.dataset_versions, :dataset_version)
    save(record, row)
  end

  def import_model_versions!(row)
    record = entity(@notion.model_versions, row)
    if record.new_record?
      record.name = record.code
      record.status = "in_review"
      record.architecture = "unknown"
    end
    # Decisions entered on the server remain authoritative across new local exports.
    chosen = @notion.model_versions.where(status: "champion").where.not(decision_by_id: nil)
    if record.decision_by_id || (row["status"] == "champion" && chosen.where.not(id: record.id).exists?)
      row = row.except("status", "decision_rationale", "decision_made_at")
    end
    optional_link(record, row, "training_run_code", @notion.training_runs, :training_run)
    optional_link(record, row, "dataset_code", @notion.dataset_versions, :dataset_version)
    save(record, row)
  end

  def import_predictions!(row)
    model = @notion.model_versions.find_by!(code: required(row, "model_code"))
    record = model.model_predictions.find_or_initialize_by(benchmark_name: required(row, "benchmark_name"), case_code: required(row, "case_code"))
    optional_link(record, row, "exercise_code", @notion.exercises, :exercise)
    save(record, row)
  end

  def import_blind_duels!(row)
    record = entity(@notion.blind_duels, row)
    record.title ||= record.code
    if record.persisted? && record.evaluator_type == "teacher_blind"
      row = row.except("status", "evaluator_type")
    end
    if row.key?("model_codes")
      codes = row["model_codes"]
      fail_bundle!("model_codes doit être un tableau de codes distincts") unless codes.is_a?(Array) && codes.uniq == codes
      record.model_version_ids = codes.map { |code| @notion.model_versions.find_by!(code: code).id }
    end
    save(record, row)
  end

  def import_blind_duel_items!(row)
    duel = @notion.blind_duels.find_by!(code: required(row, "blind_duel_code"))
    item = duel.blind_duel_items.find_or_initialize_by(case_code: required(row, "case_code"))
    optional_link(item, row, "exercise_code", @notion.exercises, :exercise)
    assign(item, row)
    if row.key?("sealed_mapping")
      mapping = row.fetch("sealed_mapping")
      fail_bundle!("sealed_mapping doit associer chaque candidat au code de son modèle") unless mapping.is_a?(Hash)
      item.sealed_mapping = mapping.transform_values { |code| duel.model_versions.find_by!(code: code).id }
    end
    candidates = item.candidate_payloads
    unless candidates.size >= 2 && candidates.keys.sort == item.sealed_mapping.keys.sort && item.sealed_mapping.values.uniq.size == candidates.size && candidates.values.all? { |v| v.is_a?(Hash) && v.present? }
      fail_bundle!("candidats incomplets ou correspondance scellée incohérente")
    end
    if item.persisted? && (item.changes.keys & %w[exercise_id prompt_text scene_key child_gesture_summary available_tools candidate_payloads sealed_mapping]).any? && item.teacher_reviews.exists?
      fail_bundle!("ce cas comporte déjà un avis ; utilise un nouveau code de cas")
    end
    item.save!
    @first_record ||= { kind: "duel_item", code: item.case_code, duel_id: duel.id, id: item.id }
    item
  end
end
