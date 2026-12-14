class CiCurriculumImporter
  # The two course progressions have their own chapters. LEC-1/L01 and CRI-1/C01
  # were catalogue examples with different objectives and may have historical reviews.
  MATHS = Meka01Importer::BLOCS_CI_MATHS.flat_map do |bloc|
    bloc.fetch(:notions).map do |code|
      { code: code, directory: "programme/niveaux/#{code}", subject: "maths", chapter: bloc.fetch(:code) }
    end
  end.freeze

  READING = (1..12).map do |number|
    code = format("L%02d", number)
    { code: code, directory: "programme/lecture_ci/unites/#{code}", subject: "lecture",
      chapter: "LECTURE-CI", chapter_name: "Parcours annuel de lecture du CI" }
  end.freeze

  CRITICAL_THINKING = (1..12).map do |number|
    code = format("PC%02d", number)
    { code: code, directory: "programme/pensee_critique_ci/unites/#{code}", subject: "critical_thinking",
      chapter: "PENSEE-CRITIQUE-CI", chapter_name: "Parcours annuel de pensée critique du CI" }
  end.freeze

  UNITS = (MATHS + READING + CRITICAL_THINKING).freeze
  RECEIPT_SOURCE = "ci_curriculum"
  RECEIPT_TITLE = "CI · Programme complet à relire"

  FILES = { course: "01_support_de_cours.md", exercises: "02_exercices.md", assessment: "03_evaluations.md" }.freeze
  M01_FILES = {
    course: %w[01_carte_notions_et_invariants.md 02_methodes_et_parcours.md],
    exercises: "03_banque_fiches_entrainement.md",
    assessment: %w[04_exercices_verification_reserves.md 05_bilan_et_passage_m02.md 06_tableau_couverture_et_avis_enseignant.md]
  }.freeze
  N01_FILES = M01_FILES

  def self.notion_for!(code:, title:, grade: GradeLevel.find_by!(code: "CI"))
    unit = self::UNITS.find { |entry| entry.fetch(:code) == code }
    raise ArgumentError, "Unité absente du programme demandé : #{code}." unless unit
    subject = Subject.find_by!(code: unit.fetch(:subject))
    chapters = grade.chapters.where(subject: subject)
    unless unit[:chapter_name]
      return chapters.find_by!(code: unit.fetch(:chapter)).notions.find_by!(code: code)
    end
    chapter = chapters.find_or_create_by!(code: unit.fetch(:chapter)) do |record|
      record.name = unit.fetch(:chapter_name)
      record.status = "active"
    end
    chapter.notions.find_or_create_by!(code: code) do |record|
      record.name = title
      record.position = code[/\d+/].to_i
    end
  end

  def initialize(source_root:, demo_teacher_code: nil, create_missions: true)
    @source_root = Pathname(source_root)
    @demo_teacher_code = demo_teacher_code.presence
    @create_missions = create_missions
    raise ArgumentError, "Une affectation demande une mission." if @demo_teacher_code && !@create_missions
  end

  def run!
    units = self.class::UNITS.map { |unit| read_unit(unit) }
    ApplicationRecord.transaction do
      grade = GradeLevel.lock.find_by!(code: "CI")
      teacher = demo_teacher if @demo_teacher_code
      entries = units.map do |unit|
        notion = self.class.notion_for!(code: unit.fetch(:code), title: unit.fetch(:title), grade: grade)
        notion.lock!
        version = import_version!(notion, unit)
        mission = mission_for!(version) if @create_missions
        mission.mission_assignments.find_or_create_by!(user: teacher) if teacher
        { code: notion.code, version: version.version_number, version_id: version.id,
          mission_code: mission&.code, status: version.status, sha256: version.content_sha256 }
      end
      receipt_for!(entries)
    end
  end

  private

  def read_unit(unit)
    code = unit.fetch(:code)
    files = code == "M01" ? M01_FILES : FILES
    paths = files.transform_values do |filenames|
      names = Array(filenames).map { |name| File.join(unit.fetch(:directory), name) }
      names.one? ? names.first : names
    end
    documents = paths.transform_values do |sources|
      Array(sources).map { |path| read_document(code, path) }.join("\n\n")
    end
    title = code == "M01" ? "Se repérer dans l’espace" : documents.fetch(:course).lines.first.delete_prefix("# #{code} · ").strip
    unit.merge(title: title, source_paths: paths, documents: documents)
  end

  def read_document(code, path)
    body = @source_root.join(path).binread.force_encoding(Encoding::UTF_8)
    raise ArgumentError, "Encodage UTF-8 invalide dans #{path}." unless body.valid_encoding?
    heading, content = body.split("\n", 2)
    valid_heading = if code == "M01"
      heading&.start_with?("# #{File.basename(path).first(2)} — ") && heading.match?(/\b[MN]01\b/)
    else
      prefix = "# #{code} · "
      heading&.start_with?(prefix) && heading.delete_prefix(prefix).present?
    end
    raise ArgumentError, "Document vide ou unité incohérente dans #{path}." unless valid_heading && content.present?
    body
  end

  def demo_teacher
    raise ArgumentError, "L’affectation de démonstration est réservée à une base locale." unless Rails.env.local?
    User.teachers.active.find_by!(code: @demo_teacher_code, demo_account: true)
  end

  def import_version!(notion, unit)
    documents = unit.fetch(:documents)
    latest = CurriculumUnitVersion.where(notion: notion).order(version_number: :desc).first
    digest = CurriculumUnitVersion.digest(*documents.values_at(:course, :exercises, :assessment))
    return latest if latest && latest.content_sha256 == digest

    CurriculumUnitVersion.create!(**documents, notion: notion, version_number: latest&.version_number.to_i + 1,
      title: unit.fetch(:title), source_paths: unit.fetch(:source_paths), status: "to_review")
  end

  def mission_for!(version)
    code = "CI-#{version.notion.code}-V#{version.version_number}"
    mission = Mission.find_or_create_by!(code: code) do |record|
      record.assign_attributes(notion: version.notion, title: "#{version.notion.code} · #{version.title}",
        mission_type: "review_unit", status: "active", target_item_ids: [ version.id ],
        description: "Relire ensemble le cours, les exercices et l’évaluation de l’unité.")
    end
    unless mission.mission_type == "review_unit" && mission.notion_id == version.notion_id && mission.target_item_ids == [ version.id ]
      raise ArgumentError, "La mission #{code} existe déjà avec une autre cible."
    end
    mission
  end

  def receipt_for!(entries)
    fingerprint = Digest::SHA256.hexdigest(JSON.generate(entries))
    ImportBatch.find_or_create_by!(source: self.class::RECEIPT_SOURCE, payload_sha256: fingerprint) do |batch|
      counts = { units: entries.size, documents: FILES.size * entries.size, missions: entries.count { |entry| entry[:mission_code] } }
      sections = counts.transform_values { |count| { sent: count, stored: count, rejected: 0 } }
      batch.assign_attributes(bundle_name: self.class::RECEIPT_TITLE, imported_at: Time.current, status: "completed",
        counts: counts,
        log_summary: "Cours, exercices et évaluations du CI à relire.",
        sync_report: { sections: sections, units: entries })
    end
  end
end
