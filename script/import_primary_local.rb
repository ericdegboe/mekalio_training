# bin/rails runner script/import_primary_local.rb
# Développement uniquement. La vérification de la réimportation appartient à la même transaction.
raise "Réservé au développement local" unless Rails.env.development?
host = ApplicationRecord.connection_db_config.configuration_hash[:host].to_s
raise "Base distante" unless ["", "localhost", "::1", "127.0.0.1"].include?(host) || host.start_with?("/")
root = Pathname(ENV.fetch("MEKA01_ROOT", Rails.root.join("../meka_01")))
directory = root.join("programme/primaire")
graph = JSON.parse(directory.join("graphe.json").read).fetch("unites")
grades = GradeLevel.where(code: PrimaryCurriculumImporter::CLASSES.drop(1))
chapters = Chapter.where(grade_level_id: grades.select(:id)).where("chapters.code LIKE 'MEKA-%'")
notions = Notion.where(chapter_id: chapters.select(:id))
exercises = Exercise.where(notion_id: notions.select(:id))
scopes = {
  GradeLevel => grades, Chapter => chapters, Notion => notions, Exercise => exercises,
  ExerciseVersion => ExerciseVersion.where(exercise_id: exercises.select(:id)),
  CurriculumUnitVersion => CurriculumUnitVersion.where(notion_id: notions.select(:id)),
  TeacherReview => TeacherReview.where(exercise_id: exercises.select(:id)),
  Mission => Mission.where(notion_id: notions.select(:id)), ImportBatch => ImportBatch.where(source: PrimaryCurriculumImporter::SOURCE)
}
totals = -> { scopes.to_h { |model, scope| [model.name, scope.count] } }
report = {}
$stdout.sync = true
ApplicationRecord.transaction do
  # Isoler seulement les fiches générées qui ont été retouchées depuis le dernier lot.
  # Les versions précédentes, les unités du CI et tous les avis restent immuables.
  editable = {Exercise => [], Mission => [], Notion => []}
  revisions = []
  retire = []
  grades.where(code: "CP2").lock.first
  last_batch = scopes.fetch(ImportBatch).where(status: "completed").order(id: :desc).first
  if last_batch
    last_batch.sync_report.fetch("ids").each do |code, (nid, vid, mid, _)|
      next if code.start_with?("CI-")
      row = notions.find_by!(id: nid, code: code)
      folder = root.join(graph.fetch(code).fetch("dossier"))
      latest = CurriculumUnitVersion.find_by!(id: vid, notion_id: nid)
      documents = CiCurriculumImporter::FILES.values.map { |name| folder.join(name).read }
      same_documents = CurriculumUnitVersion.digest(*documents) == latest.content_sha256
      expected = JSON.parse(folder.join("unite.json").read).fetch("exercices").index_by { |e| e.fetch("code") }
      changed = row.exercises.to_a.select do |entry|
        entry.metadata["fiche"] != expected.fetch(entry.code) || entry.pedagogical_intent != graph.fetch(code).fetch("methode") ||
          entry.sub_notion != graph.fetch(code).fetch("title")
      end
      next if same_documents && changed.empty?
      blank = Mission.lock.find_by!(id: mid, notion_id: nid, code: "#{code}-V#{latest.version_number}", status: "draft")
      raise "Mission déjà utilisée #{code}" if blank.mission_assignments.exists? || blank.teacher_reviews.exists? || blank.target_item_ids != [vid]
      raise "Avis existant #{code}" if TeacherReview.exists?(item_key: "unit_version_#{vid}")
      editable[Notion] << nid
      unless same_documents
        editable[Mission] << mid
        retire << blank
      end
      Exercise.where(notion_id: nid, id: changed.map(&:id)).lock.each do |entry|
        raise "Fiche protégée #{entry.code}" unless entry.validation_status == "draft" &&
          entry.metadata["source"] == PrimaryCurriculumImporter::SOURCE && !entry.teacher_reviews.exists?
        editable[Exercise] << entry.id
        revisions << entry.code
      end
    end
  end
  # Seules les empreintes des anciens enregistrements sont comparées en mémoire.
  limits = scopes.to_h { |model, scope| [model, scope.maximum(:id).to_i] }
  original = lambda do
    limits.to_h do |model, last|
      sql = "SELECT md5(COALESCE(string_agg(md5(row_to_json(t)::text), '' ORDER BY t.id), '')) FROM (#{scopes.fetch(model).to_sql}) t WHERE t.id <= #{last}"
      except = editable[model]
      sql += " AND t.id NOT IN (#{except.map(&:to_i).join(',')})" if except.present?
      [model.name, model.connection.select_value(sql)]
    end
  end
  before = original.call
  initial = totals.call
  puts "Import des unités et des situations"
  receipt = PrimaryCurriculumImporter.new(source_root: root).run!.reload
  retire.each do |old|
    new_mission = receipt.sync_report.fetch("ids").fetch(old.notion.code)[2]
    raise "Brouillon sans successeur" if old.id == new_mission
    old.update!(status: "archived")
  end
  first_pass = totals.call
  puts "Relecture en base et comparaison avec les fichiers"
  imported = receipt.sync_report.fetch("graphe")
  raise "Périmètre des notions" unless imported.keys.sort == graph.keys.sort
  ids = receipt.sync_report.fetch("ids")
  item_count = 0
  keys = Set.new
  sections = Hash.new(0)
  graph.each do |code, node|
    nid, vid, mid, total = ids.fetch(code)
    raise code unless imported.fetch(code) == node.except("amont", "aval", "empreintes").merge("notion_id" => nid)
    next if code.start_with?("CI-")
    notion = Notion.find(nid)
    version = notion.curriculum_unit_versions.find(vid)
    mission = Mission.find(mid)
    raise code unless notion.code == code && notion.prerequisites == node.fetch("prerequis")
    raise code unless notion.grade_level.code == node.fetch("classe") && notion.objectives == node.fetch("methode")
    raise code unless notion.available_tools.pluck("code").sort == node.fetch("outils").sort
    raise code unless mission.status == "draft" && mission.notion_id == nid && mission.target_item_ids == [vid] && version.status == "to_review"
    CiCurriculumImporter::FILES.each do |attribute, name|
      raise "#{code} #{name}" unless version.public_send(attribute) == root.join(node.fetch("dossier"), name).read
    end
    expected = JSON.parse(root.join(node.fetch("dossier"), "unite.json").read).fetch("exercices").index_by { |e| e.fetch("code") }
    actual = notion.exercises.includes(:exercise_versions).to_a
    raise code unless notion.typical_errors == expected.values.pluck("erreur").uniq
    raise code unless total == actual.length && expected.size == total
    actual.each do |exercise|
      ref = exercise.code
      e = expected.fetch(ref)
      raise ref unless exercise.metadata.fetch("fiche") == e && exercise.expected_answer == e.fetch("reponse")
      raise ref unless exercise.validation_status == "draft" && keys.add?(exercise.scene_key)
      raise ref unless exercise.bilan? == !ref.include?("-PRAC-") && (!exercise.bilan? || !exercise.metadata.key?("hint"))
      spec = exercise.tool_scene_spec
      raise ref unless spec && spec.fetch("tool_id") == "support_primaire"
      first = e["etapes"]&.first || e
      raise ref unless exercise.available_tools == [e.fetch("outil")]
      raise ref unless exercise.prompt_text == (first.fetch("scene_visible", first["scene"]).presence || "Écoute la lecture.")
      question = e["masquer_apres_lecture"] ? e.fetch("oral").take(2).join(" ") : first.fetch("consigne")
      raise ref unless spec.fetch("state") == {"discipline" => node.fetch("matiere"), "texte" => exercise.prompt_text, "question" => question}
      if (second = e["etapes"]&.last)
        raise ref unless spec.fetch("next_state") == {"discipline" => "CT", "texte" => second.fetch("scene"), "question" => second.fetch("consigne")}
      elsif e["masquer_apres_lecture"]
        raise ref unless spec.fetch("mask_after_reading") == true && [question, spec.fetch("recall_question")].join(" ") == e.fetch("consigne")
      end
      current = exercise.exercise_versions.detect { |v| v.version_number == exercise.current_version_number }
      raise ref unless current && !current.is_final && current.expected_answer == e.fetch("reponse") && current.scene_key == exercise.scene_key
      sections[ref.split("-")[3...-1].join("-")] += 1
      item_count += 1
    end
  end
  raise "Nombre de fiches" unless item_count == receipt.counts.fetch("exercises")
  puts "Seconde importation pour vérifier l’absence de doublons"
  replay = PrimaryCurriculumImporter.new(source_root: root).run!
  raise "Réimportation non stable" unless receipt.id == replay.id && totals.call == first_pass
  preserved = original.call
  raise "Enregistrements préexistants modifiés : #{before.keys.reject { |k| before[k] == preserved[k] }}" unless preserved == before
  report = { environnement: Rails.env, horodatage_utc: receipt.imported_at.utc.iso8601, lot: receipt.id, empreinte: receipt.payload_sha256,
    graphe_sha256: Digest::SHA256.file(directory.join("graphe.json")).hexdigest, effectifs: receipt.counts, phases: sections,
    ajouts: first_pass.to_h { |model, total| [model, total - initial.fetch(model)] },
    fiches_revisees: revisions.sort, anciens_brouillons_archives: retire.map(&:code).sort,
    controles: { textes_et_fiches_identiques: true, reimportation_stable: true, historiques_preserves: true, missions_en_brouillon: true } }
end
raise "Lot absent après validation" unless ImportBatch.where(id: report.fetch(:lot), status: "completed").exists?
destination = directory.join("IMPORT_LOCAL.json")
if destination.exist?
  previous = JSON.parse(destination.read)
  if previous.fetch("lot") == report.fetch(:lot)
    raise "Lot incohérent" unless previous.fetch("empreinte") == report.fetch(:empreinte)
  else
    report[:lots_precedents] = previous.fetch("lots_precedents", []) + [previous.except("lots_precedents")]
    destination.write(JSON.pretty_generate(report) + "\n")
  end
else
  destination.write(JSON.pretty_generate(report) + "\n")
end
puts JSON.pretty_generate(report.except(:lots_precedents, :fiches_revisees, :anciens_brouillons_archives))
