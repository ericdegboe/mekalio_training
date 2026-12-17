# The generated graph is the manifest. Only new, grade-qualified chapters
# are writable. The 46 CI rows are resolved by chapter, never by code alone.
class PrimaryCurriculumImporter
  SOURCE = "primary_curriculum_v1".freeze
  CLASSES = %w[CI CP2 CE1 CE2 CM1 CM2].freeze
  SUBJECTS = { "MATH" => %w[maths M], "READ" => %w[lecture L], "CT" => %w[critical_thinking PC] }.freeze
  PHASES = { "PRAC" => "initial", "IND" => "transfer", "RET" => "retention", "ASMT" => "assessment" }.freeze
  TOOL_LABELS = {
    "barres_parties" => "barres pour les parties et le tout", "barres_alignées" => "barres alignées",
    "réseau" => "rangées de points ou de cases", "grille_cent" => "grille de cent cases",
    "boîte_solides" => "boîte de solides", "tampon" => "solides pour faire des empreintes",
    "machine" => "schéma de la transformation", "bande_fraction" => "bande à partager en parts égales",
    "tableau_proportion" => "tableau de proportionnalité", "plateau_distribution" => "plateau de partage",
    "bande_phrase" => "texte sur une bande", "frise_recit" => "cartes du récit à ordonner",
    "cartes_lettres_sons" => "cartes de lettres et de sons", "rail_fusion" => "bandes de lecture et d’assemblage",
    "clavier_restreint" => "clavier à choix limité", "pc_duo_preuve" => "indices à comparer",
    "pc_cachettes_volets" => "cases à cacher et à découvrir", "pc_tri_machine" => "cartes à trier",
    "pc_temoin_acces" => "témoins et informations reçues", "pc_fait_bulles" => "documents datés à comparer",
    "pc_essai_comparateur" => "tableau des essais", "pc_gout_vs_essai" => "étiquettes « avis » et « preuve »",
    "pc_solutions_contraintes" => "choix à vérifier condition par condition"
  }.freeze

  def self.tool_label(code)
    TOOL_LABELS.fetch(code) { code.tr("_", " ") }
  end

  def initialize(source_root: ENV.fetch("MEKA01_ROOT", Rails.root.join("../meka_01")))
    @root = Pathname(source_root)
    @manifest = JSON.parse(@root.join("programme/primaire/graphe.json").read)
    @nodes = @manifest.fetch("unites")
    @grade = {}
    @chapters = {}
    @entries = {}
  end

  def run!
    check_graph!
    ApplicationRecord.transaction do
      # Reuse the previous graph's anchors during CP–CM2 revisions. No lock
      # or query on the first year's curriculum or running training jobs.
      GradeLevel.lock.find_by(code: "CP2")
      prior = ImportBatch.where(source: SOURCE, status: "completed").order(id: :desc).first
      ci = GradeLevel.find_by!(code: "CI") unless prior
      CiCurriculumImporter::UNITS.each do |unit|
        if prior
          key = "CI-#{unit.fetch(:code)}"
          anchor = prior.sync_report.fetch("graphe").fetch(key).except("notion_id")
          raise ArgumentError, "Modification hors périmètre #{key}" unless @nodes.fetch(key).except("empreintes", "amont", "aval") == anchor
          @entries[key] = prior.sync_report.fetch("ids").fetch(key)
          next
        end
        notion = ci.chapters.find_by!(code: unit.fetch(:chapter)).notions.find_by!(code: unit.fetch(:code))
        version = notion.curriculum_unit_versions.order(version_number: :desc).first!
        @entries["CI-#{notion.code}"] = [notion.id, version.id]
      end
      @nodes.each_value { |n| import!(n) unless n.fetch("classe") == "CI" }
      receipt!
    end
  end

  private

  def check_graph!
    raise ArgumentError, "Version du graphe" unless @manifest["schema"] == 1 && @manifest["classes"] == CLASSES
    order = @manifest.fetch("ordre")
    raise ArgumentError, "Index des notions" unless order == @nodes.keys
    seen = Set.new
    @nodes.each do |id, node|
      grade, code = id.split("-", 2)
      prefix = SUBJECTS.fetch(node.fetch("matiere")).last
      valid = node["id"] == id && node["classe"] == grade && CLASSES.include?(grade) && code&.match?(/\A#{prefix}\d{2}\z/)
      raise ArgumentError, "Notion invalide #{id}" unless valid
      raise ArgumentError, "Prérequis absent ou cycle #{id}" unless node.fetch("prerequis").all? { |k| seen.include?(k) }
      %w[passerelles rappels reemplois].each do |field|
        node.fetch(field, []).each { |link| @nodes.fetch(link.fetch("id")) }
      end
      %w[atelier defi].each do |field|
        next unless (host = node["#{field}_id"])
        document = @nodes.fetch(host).fetch(field)
        raise ArgumentError, "Renvoi absent #{id}" unless document.fetch("unites").include?(id)
        document.fetch("unites").each { |ref| @nodes.fetch(ref) }
        next unless id == host
        file = @root.join("programme/primaire", grade, "#{field.upcase}.md")
        raise ArgumentError, "Document modifié #{file}" unless document.fetch("texte") == file.read
      end
      seen << id
    end
    expected = CiCurriculumImporter::UNITS.map { |unit| "CI-#{unit.fetch(:code)}" }
    raise ArgumentError, "Périmètre CI" unless order.grep(/\ACI-/).sort == expected.sort
    CLASSES.drop(1).product(SUBJECTS.keys).each do |grade, subject|
      raise ArgumentError, "Parcours absent #{grade} #{subject}" unless @nodes.values.any? { |n| n["classe"] == grade && n["matiere"] == subject }
    end
  end

  def chapter!(g, m)
    @chapters[[g,m]] ||= begin
      grade = @grade[g] ||= GradeLevel.find_or_create_by!(code: g) do |record|
        record.name = g
        record.position = CLASSES.index(g) + 1
      end
      subject = Subject.find_by!(code: SUBJECTS.fetch(m).first)
      grade.chapters.find_or_create_by!(code: "MEKA-#{g}-#{m}", subject: subject) do |record|
        record.name = "#{@manifest.fetch("matieres").fetch(m)} · #{g == 'CP2' ? 'CP / CP2' : g}"
        record.status = "active"
        record.position = 1
      end
    end
  end

  def read!(n, name)
    path = @root.join(n.fetch("dossier"), name)
    body = path.binread.force_encoding("UTF-8")
    unless body.valid_encoding? && body.present? && Digest::SHA256.hexdigest(body) == n.fetch("empreintes").fetch(name)
      raise ArgumentError, "Recompiler le graphe après modification de #{path}"
    end
    body
  end

  def import!(node)
    g, m, id = node.values_at("classe", "matiere", "id")
    short = id.split("-").last
    path = "programme/primaire/#{g}/#{m}/#{short}"
    raise ArgumentError, "Dossier incohérent #{id}" unless path == node.fetch("dossier")
    data = JSON.parse(read!(node, "unite.json"))
    %w[id title invariant methode institutionnalisation prerequis transfert sources].each do |field|
      raise ArgumentError, "Divergence #{id} #{field}" unless data.fetch(field) == node.fetch(field)
    end
    docs = CiCurriculumImporter::FILES.transform_values { |name| read!(node, name) }
    cards = data.fetch("exercices")
    notion = chapter!(g, m).notions.find_or_initialize_by(code: id)
    notion.assign_attributes(name: node.fetch("title"), position: short.last(2).to_i, summary: node.fetch("transfert"),
      objectives: node.fetch("methode"), prerequisites: node.fetch("prerequis"),
      invariants: [{code: "#{id}-INV", name: "Ce qui reste vrai", description: node.fetch("invariant")},
        {code: "#{id}-INST", name: "Institutionnalisation", description: node.fetch("institutionnalisation")}],
      available_tools: node.fetch("outils").map { |t| {code: t, label: self.class.tool_label(t), desc: "Support prévu dans les fiches"} },
      typical_errors: cards.pluck("erreur").uniq,
      imperative_rules: ["Décrire seulement les gestes observés.", "Distinguer réussite aidée et reprise autonome.",
        "Réserver les deux formes du bilan à des passations distinctes."])
    notion.save! if notion.changed?
    version = notion.curriculum_unit_versions.order(version_number: :desc).first
    digest = CurriculumUnitVersion.digest(*docs.values_at(:course, :exercises, :assessment))
    unless version&.content_sha256 == digest
      paths = CiCurriculumImporter::FILES.transform_values { |name| "#{path}/#{name}" }
      version = notion.curriculum_unit_versions.create!(**docs, version_number: version&.version_number.to_i + 1,
        title: node.fetch("title"), status: "to_review", source_paths: paths)
    end
    mission = Mission.find_or_create_by!(code: "#{id}-V#{version.version_number}") do |record|
      record.assign_attributes(notion: notion, title: "#{id} · #{version.title}", status: "draft", mission_type: "review_unit",
        target_item_ids: [version.id], description: "Vérifier les acquis, les situations, les corrigés et le bilan.")
    end
    unless mission.notion_id == notion.id && mission.target_item_ids == [version.id] && mission.mission_type == "review_unit"
      raise ArgumentError, "Autre mission portant le code #{mission.code}"
    end
    current = notion.exercises.includes(:exercise_versions).index_by(&:code)
    raise ArgumentError, "Disparition ou doublon de fiche #{id}" if (current.keys - cards.pluck("code")).any? || cards.pluck("code").uniq.size != cards.size
    cards.each do |e|
      code = e.fetch("code")
      unless code.match?(/\A#{g}-#{m}-#{short.last(2)}-(?:PRAC|IND|RET|ASMT-[AB])-\d{2}(?:-[A-Z])?\z/) &&
          docs.fetch(code.include?("-PRAC-") ? :exercises : :assessment).include?(code)
        raise ArgumentError, "Référence absente #{code}"
      end
      card!(current[code] || notion.exercises.build(code: code), e, node)
    end
    @entries[id] = [notion.id, version.id, mission.id, cards.size]
  end

  def card!(exercise, e, node)
    code = e.fetch("code")
    role = code.split("-")[3]
    if e.key?("etapes")
      raise ArgumentError, "Volets incomplets #{code}" unless node["matiere"] == "CT" && e["etapes"].is_a?(Array) &&
        e["etapes"].size == 2 && e["etapes"].all? { |part| part.is_a?(Hash) && part.keys.sort == %w[consigne scene] &&
          part.values.all? { |v| v.is_a?(String) && v.present? } }
    end
    if e["masquer_apres_lecture"] && (node["matiere"] != "READ" || e["audio_adulte"].present? || e["masquer_apres_lecture"] != true)
      raise ArgumentError, "Masquage incompatible #{code}"
    end
    first = e["etapes"]&.first || e
    visible = first.fetch("scene_visible", first.fetch("scene")).presence || "Écoute la lecture."
    state = { "discipline" => node.fetch("matiere"), "texte" => visible, "question" => first.fetch("consigne") }
    meta = { "source" => SOURCE, "phase" => PHASES.fetch(role), "curriculum_source_codes" => [code],
      "consigne" => first.fetch("consigne"), "scene_title" => "#{e.fetch('type')} · #{code.split('-').drop(3).join(' ')}",
      "tool_id" => "support_primaire", "tool_state" => state, "fiche" => e }
    meta["hint"] = e.fetch("relance") if role == "PRAC"
    exercise.assign_attributes(title: e.fetch("type"), family: e.fetch("type"), split: role == "PRAC" ? "train" : "bilan",
      sub_notion: node.fetch("title"), scene_key: "SC-#{code}", prompt_text: visible,
      expected_answer: e.fetch("reponse"), pedagogical_intent: node.fetch("methode"),
      available_tools: [e.fetch("outil")], metadata: meta)
    return unless exercise.changed?
    if exercise.persisted?
      unless exercise.validation_status == "draft" && exercise.metadata_was["source"] == SOURCE && !exercise.teacher_reviews.exists?
        raise ArgumentError, "Modification protégée #{code}"
      end
      exercise.current_version_number += 1
    end
    exercise.save!
    prompts = e["etapes"]&.map { |part| part.values_at("scene", "consigne").join("\n") } ||
      [[exercise.prompt_text, e.fetch("consigne")].join("\n")]
    exercise.exercise_versions.create!(version_number: exercise.current_version_number, prompt_text: prompts.join("\n\n"),
      expected_answer: exercise.expected_answer, scene_key: exercise.scene_key, verdict: "draft",
      change_summary: "Support et corrigé proposés pour relecture.")
  end

  def receipt!
    fingerprint = Digest::SHA256.hexdigest(JSON.generate([@manifest, @entries]))
    ImportBatch.find_or_create_by!(source: SOURCE, payload_sha256: fingerprint) do |batch|
      count = @entries.values.count { |v| v[2] }
      cards = @entries.values.sum { |v| v[3].to_i }
      counts = { units: count, documents: count * 3, missions: count, exercises: cards, scenes: cards, graph_nodes: @entries.size }
      sections = counts.transform_values { |v| {sent: v, stored: v, rejected: 0} }
      graph = @nodes.transform_values do |n|
        n.except("empreintes", "aval", "amont").merge("notion_id" => @entries.fetch(n["id"]).first)
      end
      batch.assign_attributes(bundle_name: "Primaire · CP2 à CM2 et graphe depuis le CI", imported_at: Time.current, counts: counts,
        status: "completed", log_summary: "Propositions à relire, sans affectation.", sync_report: {sections: sections, graphe: graph, ids: @entries})
    end
  end
end
