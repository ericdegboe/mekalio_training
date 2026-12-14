require "json"
require "digest"

class Meka01Importer
  DEFAULT_SOURCE_ROOT = "/Users/ericdegboe/Documents/Projects/Believe/Model_Meka/meka_01"

  BLOCS_CI_MATHS = [
    { code: "BLOC-1", name: "Espace, logique & pré-numérique", description: "Repérage spatial, tri, classements, rythmes et correspondance terme à terme.", notions: %w[M01 M02 M03] },
    { code: "BLOC-2", name: "Nombres de 0 à 10 & amis du 10", description: "Subitisation, boîtes à 5 et 10, comparaisons, liaisons numériques et compléments à 10.", notions: %w[M04 M05 M06 M07 M08] },
    { code: "BLOC-3", name: "Calculs de 0 à 10 (addition & soustraction)", description: "Sens de l’addition, soustraction, liens addition/soustraction et problèmes simples.", notions: %w[M09 M10 M11] },
    { code: "BLOC-4", name: "Nombres de 11 à 20 & passage à la dizaine", description: "Dizaine + unités, comparaisons jusqu’à 20, passage par 10 en addition et soustraction.", notions: %w[M12 M13 M14 M15] },
    { code: "BLOC-5", name: "Nombres de 20 à 100 & opérations", description: "Dizaines entières, numération jusqu’à 100, additions et soustractions sans retenue puis problèmes à barres.", notions: %w[M16 M17 M18 M19 M20] },
    { code: "BLOC-6", name: "Géométrie, grandeurs & mesures", description: "Lignes, formes planes, solides usuels, quadrillage, longueurs, masses, capacités et petites monnaies.", notions: %w[M21 M22] }
  ].freeze

  N01_TOOLS = [
    { code: "aucun_outil", label: "Parole seule", desc: "Laisser l’enfant observer et chercher sans surcharge visuelle." },
    { code: "surligner_zone", label: "Surligner une zone", desc: "Mettre en évidence un repère ou une région sans révéler la réponse." },
    { code: "tracer_fleche", label: "Tracer une flèche", desc: "Indiquer un sens de déplacement ou un regard sur la scène." },
    { code: "afficher_aplomb_support", label: "Afficher l’aplomb / support", desc: "Montrer la zone sous le plateau ou la ligne de contact du support." },
    { code: "passer_en_mode_toucher", label: "Passer en mode toucher", desc: "Simplifier temporairement un glisser-déposer bloqué en simple toucher." }
  ].freeze

  N01_IMPERATIVE_RULES = [
    "Toujours partir du geste réellement observé par l’application (jamais d’indice générique ni d’hallucination).",
    "Ne jamais donner directement la réponse ni nommer l’objet cible lorsqu’il s’agit d’un choix binaire.",
    "N’utiliser passer_en_mode_toucher que si l’enfant bloque techniquement sur le glisser-déposer (ex. plusieurs touches sans déplacer) — jamais après un déplacement réussi mais mal placé.",
    "Respecter exactement la géométrie de la scène (sur ≠ au-dessus sans contact, sous ≠ à côté par terre, dedans ≠ sur le trait).",
    "Phrases très courtes, bienveillantes, en français simple adapté à un enfant de 6 ans (CI / CP1)."
  ].freeze

  def initialize(source_root: DEFAULT_SOURCE_ROOT)
    @root = Pathname.new(source_root)
    @counts = Hash.new(0)
  end

  def run!
    raise "Dossier source introuvable : #{@root}" unless @root.exist?

    ActiveRecord::Base.transaction do
      @users = seed_users_and_token!
      @n01 = import_curriculum!
      import_n01_exercises_and_versions!
      import_simulated_dialogues!
      import_datasets_and_examples!
      import_training_runs_and_models!
      import_predictions!
      import_blind_duels!
      seed_starter_missions_and_sample_reviews! if @users[:awa]
      record_import_batch!
    end

    @counts
  end

  # Refresh laboratory evidence independently of accounts, assignments and human decisions.
  def refresh_evidence!
    @n01 = Notion.joins(chapter: [ :grade_level, :subject ]).find_by!(
      code: "M01", chapters: { code: "BLOC-1" }, grade_levels: { code: "CI" }, subjects: { code: "maths" }
    )
    ActiveRecord::Base.transaction do
      import_datasets_and_examples!
      import_training_runs_and_models!
      import_simulated_dialogues!
      import_student_exercises!
      refresh_holdout_context!
      import_predictions!
      import_blind_duels!(include_teacher: false)
      refresh_teacher_tool_evidence!
    end
    @counts
  end

  private

  def refresh_holdout_context!
    %w[res3 duel2].each do |lot|
      path = @root.join("experiences/10_lora_n01_v5_e4b/duel_aveugle_v5_vs_v4/aveugle_public/grille_v5_vs_v4_#{lot}.json")
      JSON.parse(path.read).fetch("cas").each do |row|
        exercise = @n01.exercises.find_by(code: row.fetch("duel_id"))
        next unless exercise
        exercise.update!(metadata: exercise.metadata.merge(row.slice("scene_description", "ordre_objets", "outils_deja_actifs", "reperes_autorises")))
      end
    end
  end

  def seed_users_and_token!
    unless Rails.env.local? && ENV["MEKALIO_DEMO"] == "1"
      admin = User.available_for_login.admins.order(:id).first
      unless admin
        email = ENV.fetch("MEKALIO_ADMIN_EMAIL")
        admin = User.create!(email: email, name: "Administration Mekalio", role: "admin",
                             password: ENV.fetch("MEKALIO_ADMIN_PASSWORD"), invitation_accepted_at: Time.current)
      end
      return { admin: admin }
    end

    admin = User.find_or_initialize_by(email: "eric@mekalio.org")
    admin.demo_account = true if admin.new_record?
    admin.assign_attributes(
      name: "Eric Degboe",
      role: "admin",
      code: "ADM-01",
      specialty: "Fondateur · Pilotage IA & Pédagogie",
      active: true,
      invitation_accepted_at: admin.invitation_accepted_at || Time.current
    )
    admin.password = "mekalio-admin-2026" if admin.new_record?
    admin.save!

    awa = User.find_or_initialize_by(email: "awa.prof@mekalio.org")
    awa.demo_account = true if awa.new_record?
    awa.assign_attributes(
      name: "Awa Mensah",
      role: "teacher",
      code: "ENS-01",
      specialty: "CI / CP1 · Mathématiques & Lecture",
      invited_by: admin,
      invitation_sent_at: 4.days.ago,
      invitation_accepted_at: 3.days.ago,
      active: true
    )
    awa.password = "mekalio-prof-2026" if awa.new_record?
    awa.save!

    koffi = User.find_or_initialize_by(email: "koffi.prof@mekalio.org")
    koffi.demo_account = true if koffi.new_record?
    koffi.assign_attributes(
      name: "Koffi Agbo",
      role: "teacher",
      code: "ENS-02",
      specialty: "CI / CP1 · Mathématiques",
      invited_by: admin,
      invitation_sent_at: 2.days.ago,
      invitation_accepted_at: 1.day.ago,
      active: true
    )
    koffi.password = "mekalio-prof-2026" if koffi.new_record?
    koffi.save!

    nadia = User.find_or_initialize_by(email: "nadia.prof@mekalio.org")
    nadia.demo_account = true if nadia.new_record?
    nadia.assign_attributes(
      name: "Nadia Touré",
      role: "teacher",
      code: "ENS-03",
      specialty: "CP2 · Mathématiques & Critical Thinking",
      invited_by: admin,
      invitation_token: nadia.invitation_accepted_at ? nil : (nadia.invitation_token || SecureRandom.urlsafe_base64(24)),
      invitation_sent_at: 1.day.ago,
      active: true
    )
    nadia.password = SecureRandom.hex(16) if nadia.new_record?
    nadia.save!

    observer = User.find_or_initialize_by(email: "observateur@mekalio.org")
    observer.demo_account = true if observer.new_record?
    observer.assign_attributes(
      name: "Claire Koné",
      role: "viewer",
      code: "OBS-01",
      specialty: "Direction pédagogique · Lecture seule",
      invited_by: admin,
      invitation_sent_at: 2.days.ago,
      invitation_accepted_at: 2.days.ago,
      active: true
    )
    observer.password = "mekalio-view-2026" if observer.new_record?
    observer.save!

    # Ensure deterministic local sync API token for dev CLI
    if admin.api_tokens.active.none?
      token_record, raw = ApiToken.issue_for!(user: admin, name: "CLI Sync Local (Mac)")
      FileUtils.mkdir_p(Rails.root.join("tmp"))
      File.write(Rails.root.join("tmp/dev_api_token.txt"), "#{raw}\n", perm: 0o600)
      @counts[:api_tokens] += 1 if token_record
    end

    @counts[:users] = User.count
    { admin: admin, awa: awa, koffi: koffi, nadia: nadia, observer: observer }
  end

  def import_curriculum!
    ci = GradeLevel.find_or_create_by!(code: "CI") do |g|
      g.name = "CI / CP1"
      g.age_range = "6 – 7 ans"
      g.position = 1
      g.description = "Cours d’Initiation / Cours Préparatoire 1 — programme socle Bénin & Côte d’Ivoire."
    end
    cp2 = GradeLevel.find_or_create_by!(code: "CP2") do |g|
      g.name = "CP2"
      g.age_range = "7 – 8 ans"
      g.position = 2
      g.description = "Cours Préparatoire 2 — consolidation numération, calcul et lecture autonome."
    end
    ce1 = GradeLevel.find_or_create_by!(code: "CE1") do |g|
      g.name = "CE1"
      g.age_range = "8 – 9 ans"
      g.position = 3
      g.description = "Cours Élémentaire 1 — multiplication, raisonnement et compréhension fine."
    end

    maths = Subject.find_or_create_by!(code: "maths") do |s|
      s.name = "Mathématiques"
      s.color = "#8B7CFF"
      s.position = 1
      s.description = "Programme Mekalio Maths — manipulations concrètes, représentations visuelles et abstraction."
    end
    lecture = Subject.find_or_create_by!(code: "lecture") do |s|
      s.name = "Lecture"
      s.color = "#3DD68C"
      s.position = 2
      s.description = "Décodage phonémique, conscience syllabique, fluence et compréhension orale/écrite."
    end
    critical = Subject.find_or_create_by!(code: "critical_thinking") do |s|
      s.name = "Critical Thinking"
      s.color = "#D9862A"
      s.position = 3
      s.description = "Observation, comparaison, cause-effet, tri argumenté et détection d’intrus."
    end

    # Parse all 22 notions from guide_mekalio_maths_ci_cp1.md
    guide_text = File.read(@root.join("programme/guide_mekalio_maths_ci_cp1.md"))
    parsed_notions = parse_guide_notions(guide_text)
    n01_invariants = parse_n01_invariants

    n01_record = nil
    BLOCS_CI_MATHS.each_with_index do |bloc, idx|
      chapter = Chapter.find_or_initialize_by(grade_level: ci, subject: maths, code: bloc[:code])
      chapter.assign_attributes(
        name: bloc[:name],
        description: bloc[:description],
        position: idx + 1,
        status: bloc[:code] == "BLOC-1" ? "active" : "planned"
      )
      chapter.save!
      @counts[:chapters] += 1

      bloc[:notions].each_with_index do |ncode, nidx|
        info = parsed_notions[ncode] || { name: ncode, objectives: "", prerequisites: [], tools: [], errors: [] }
        notion = Notion.find_or_initialize_by(chapter: chapter, code: ncode)
        notion.assign_attributes(
          name: info[:name],
          summary: info[:summary].presence || info[:objectives].to_s.truncate(240),
          objectives: info[:objectives],
          prerequisites: info[:prerequisites],
          invariants: ncode == "M01" ? n01_invariants : info[:invariants],
          available_tools: ncode == "M01" ? N01_TOOLS : info[:tools],
          imperative_rules: ncode == "M01" ? N01_IMPERATIVE_RULES : [],
          typical_errors: info[:errors],
          status: ncode == "M01" ? "pilot" : "planned",
          position: (idx * 10) + nidx + 1
        )
        notion.save!
        @counts[:notions] += 1
        n01_record = notion if ncode == "M01"
      end
    end

    # Multi-subject & multi-grade starter structure (so Lecture, Critical Thinking, CP2, CE1 are live in catalog)
    seed_extra_catalog!(ci: ci, cp2: cp2, ce1: ce1, maths: maths, lecture: lecture, critical: critical)

    n01_record
  end

  def seed_extra_catalog!(ci:, cp2:, ce1:, maths:, lecture:, critical:)
    extras = [
      [ ci, lecture, "LEC-1", "Sons, voyelles & conscience phonologique", "planned", [
        [ "L01", "Discriminer les sons d’attaque et les voyelles simples", "Identifier a, i, o, u, e à l’oral et associer le graphème." ],
        [ "L02", "Fusionner une consonne et une voyelle (CV)", "Lire et former les premières syllabes simples (ma, pa, la, ta)." ]
      ] ],
      [ ci, critical, "CRI-1", "Observer, comparer & repérer un intrus", "planned", [
        [ "C01", "Justifier un classement selon un critère observable", "Expliquer pourquoi un objet appartient ou non à un groupe." ],
        [ "C02", "Relier une cause simple à son effet", "Anticiper le résultat d’une action dans une petite scène imagée." ]
      ] ],
      [ cp2, maths, "CP2-B1", "Numération jusqu’à 1000 & calcul posé", "planned", [
        [ "M01", "Centaines, dizaines et unités (base 10)", "Construire et décomposer les nombres jusqu’à 1000." ]
      ] ],
      [ ce1, critical, "CE1-C1", "Indices, preuves et contre-exemples", "planned", [
        [ "C10", "Distinguer un fait observé d’une supposition", "Vérifier une affirmation à partir d’indices visuels ou textuels." ]
      ] ]
    ]

    extras.each_with_index do |(grade, subj, ccode, cname, cstatus, nlist), idx|
      ch = Chapter.find_or_initialize_by(grade_level: grade, subject: subj, code: ccode)
      ch.assign_attributes(name: cname, status: cstatus, position: idx + 1, description: "Programme #{grade.name} — #{subj.name}.")
      ch.save!
      nlist.each_with_index do |(ncode, nname, nsum), nidx|
        n = Notion.find_or_initialize_by(chapter: ch, code: ncode)
        n.assign_attributes(name: nname, summary: nsum, objectives: nsum, status: "planned", position: nidx + 1)
        n.save!
      end
    end
  end

  def parse_guide_notions(text)
    result = {}
    sections = text.split(/(?=^## [MN]\d{2}\s+—)/)
    sections.each do |sec|
      m = sec.match(/^## ([MN]\d{2})\s+—\s+(.+)$/)
      next unless m
      code = m[1].sub(/\AN/, "M")
      name = m[2].strip.gsub(/★\s*/, "")

      obj = extract_subsection(sec, "### 1\\.")
      prereq_txt = extract_subsection(sec, "### 2\\.")
      tools_txt = extract_subsection(sec, "### 3\\.")
      err_txt = extract_subsection(sec, "### 5\\.")

      prereqs = prereq_txt.scan(/\b[MN]\d{2}\b/).map { |c| c.sub(/\AN/, "M") }.uniq - [ code ]
      tools = tools_txt.lines.grep(/^\s*[-*]\s+/).first(6).map do |l|
        clean = l.sub(/^\s*[-*]\s+/, "").gsub("**", "").strip
        { "code" => clean.parameterize.underscore.first(32), "label" => clean.split(/[:—–]/).first.to_s.strip.first(48), "desc" => clean }
      end
      errors = err_txt.lines.grep(/^\s*[-*]\s+/).first(6).map { |l| l.sub(/^\s*[-*]\s+/, "").gsub("**", "").strip.truncate(180) }

      result[code] = {
        name: name,
        summary: obj.lines.reject { |l| l.strip.empty? }.first(2).join(" ").gsub("**", "").strip.truncate(260),
        objectives: obj.gsub("**", "").strip.truncate(1200),
        prerequisites: prereqs,
        invariants: [],
        tools: tools,
        errors: errors
      }
    end
    result
  end

  def extract_subsection(section_text, heading_regex)
    m = section_text.match(/#{heading_regex}[^\n]*\n(.*?)(?=\n### |\z)/m)
    m ? m[1].strip : ""
  end

  def parse_n01_invariants
    path = @root.join("programme/niveaux/M01/01_carte_notions_et_invariants.md")
    path = @root.join("programme/niveaux/N01/01_carte_notions_et_invariants.md") unless path.exist?
    return default_n01_invariants unless path.exist?
    txt = File.read(path)
    items = []
    txt.scan(/^###\s+([MN]01\.\d+)\s*[—–-]\s*(.+)$\n(.*?)(?=\n###\s+[MN]01\.|\n##\s+|\z)/m) do |code, title, body|
      clean_body = body.lines.reject { |l| l.strip.empty? }.first(4).join(" ").gsub(/[*`]/, "").strip
      items << {
        "code" => code.strip.sub(/\AN/, "M"),
        "name" => title.strip,
        "description" => clean_body.truncate(280)
      }
    end
    items.any? ? items : default_n01_invariants
  end

  def default_n01_invariants
    [
      { "code" => "M01.1", "name" => "Sur / sous", "description" => "Contact sur le dessus d’un support vs directement sous le plateau (pas à côté par terre)." },
      { "code" => "M01.2", "name" => "Au-dessus / au-dessous", "description" => "Plus haut ou plus bas sans contact obligatoire avec le support." },
      { "code" => "M01.3", "name" => "Dedans / dehors / sur le bord", "description" => "Frontière fermée : intérieur strict, extérieur strict, ou posé sur le contour." },
      { "code" => "M01.4", "name" => "Devant / derrière", "description" => "Repère orienté (face à la scène ou sens de déplacement du personnage)." },
      { "code" => "M01.5", "name" => "À gauche / à droite", "description" => "Latéralité par rapport à l’écran de l’enfant (repère fixe)." },
      { "code" => "M01.6", "name" => "Entre", "description" => "Positionné dans l’intervalle délimité par exactement deux repères." },
      { "code" => "M01.7", "name" => "Près de / loin de", "description" => "Comparaison relative de distance à un point de référence unique." },
      { "code" => "M01.8", "name" => "Premier / dernier / avant / après", "description" => "Ordre orienté dans une file selon la direction de marche." },
      { "code" => "M01.9", "name" => "Combinaison de 2 repères", "description" => "Satisfaire simultanément deux contraintes spatiales (ex. dedans ET près de)." }
    ]
  end

  def import_n01_exercises_and_versions!
    import_student_exercises!
    import_holdout_exercises!
  end

  STUDENT_SOURCE = "relecture_enseignants/n01/data_n01.js"
  DOSSIER_REVIEW = "programme/niveaux/M01/REVUE_01.md"
  LEGACY_DRAFT_SUMMARY = "Rédaction initiale de la banque N01 (scène + distracteur pédagogique)."
  LEGACY_FINAL_SUMMARY = "Validation REVUE_01 : consigne clarifiée pour un enfant de 6 ans, unicité de la réponse vérifiée."

  def import_student_exercises!
    data_path = @root.join(STUDENT_SOURCE)
    parsed = extract_js_object(data_path)
    review = @root.join(DOSSIER_REVIEW).read
    provenance = {
      "source" => STUDENT_SOURCE, "source_sha256" => sha_of(data_path), "source_version" => parsed.fetch("meta").fetch("version"),
      "dossier_review" => { "path" => DOSSIER_REVIEW,
        "scope" => review.lines.find { |line| line.start_with?("**") }&.delete("*")&.strip,
        "decision" => review.lines.find { |line| line.start_with?("**Décision.") }&.delete("*")&.strip }
    }
    { "exercices" => "train", "bilan" => "bilan" }.each do |section, split|
      parsed.fetch(section).each { |row| upsert_student_exercise!(row, split, provenance) }
    end
  end

  def upsert_student_exercise!(row, split, provenance)
    exercise = Exercise.find_or_initialize_by(notion: @n01, code: row.fetch("id"))
    snapshot = {
      prompt_text: row["consigne"].presence || row.fetch("titre"), expected_answer: row["reponse_attendue"], scene_key: row["sceneId"]
    }

    # Only repair entries owned by the historical importer. A separately edited version stays current.
    if exercise.persisted?
      return unless exercise.metadata["source"] == STUDENT_SOURCE
      current = exercise.final_version
      legacy = current&.change_summary == LEGACY_FINAL_SUMMARY && current.validator_label == "Revue interne + V4 Pro"
      source_snapshot = exercise.metadata["source_version"].present? && current&.validator_label == "Source éditoriale"
      return unless legacy || source_snapshot
      return if exercise.exercise_versions.exists?(["version_number > ?", current.version_number])
      return unless exercise.slice(*snapshot.keys) == current.slice(*snapshot.keys)
      return if legacy && current.slice(*snapshot.keys) != snapshot.stringify_keys
    end

    version = if exercise.new_record?
      exercise.exercise_versions.build(version_number: 1)
    elsif legacy || current.slice(*snapshot.keys) == snapshot.stringify_keys
      current
    else
      exercise.exercise_versions.build(version_number: exercise.exercise_versions.maximum(:version_number) + 1)
    end

    exercise.assign_attributes(
      title: row["titre"].presence || row.fetch("id"), internal_ref: row["ref_interne"], sub_notion: row["notion"],
      split: split, pedagogical_intent: row["intention"].presence || row["ce_qui_est_verifie"],
      metadata: exercise.metadata.merge(provenance), current_version_number: version.version_number, **snapshot
    )
    if exercise.new_record? || (legacy && exercise.validation_status == "validated" && exercise.validation_passes_count == 2)
      exercise.validation_status = "pending"
      exercise.validation_passes_count = 0
    end
    version.assign_attributes(**snapshot, validator_label: "Source éditoriale", is_final: false, verdict: "documented",
      reviewed_at: nil, created_by: nil, change_summary: "Fiche du livret de relecture, édition #{provenance.fetch('source_version')}.")
    exercise.save!
    version.save!

    if legacy
      draft = exercise.exercise_versions.find_by(version_number: 1, change_summary: LEGACY_DRAFT_SUMMARY, validator_label: "V4 Pro · Contrôle initial")
      if draft && draft.slice(*snapshot.keys) == snapshot.stringify_keys
        draft.update!(validator_label: nil, reviewed_at: nil, created_by: nil, verdict: "legacy_copy",
          change_summary: "Copie produite par l’ancien import, conservée pour les références existantes.")
      end
    end
    @counts[:student_exercises] += 1
  end

  def import_holdout_exercises!
    sources = [
      [ "holdout_res3", @root.join("experiences/10_lora_n01_v5_e4b/duel_aveugle_v5_vs_v4/aveugle_public/grille_v5_vs_v4_res3.json") ],
      [ "holdout_duel2", @root.join("experiences/10_lora_n01_v5_e4b/duel_aveugle_v5_vs_v4/aveugle_public/grille_v5_vs_v4_duel2.json") ]
    ]

    sources.each do |split, path|
      next unless path.exist?
      data = JSON.parse(File.read(path))
      (data["cas"] || []).each do |c|
        code = c["duel_id"]
        ex = Exercise.find_or_initialize_by(notion: @n01, code: code)
        ex.assign_attributes(
          internal_ref: c["paire_id"],
          sub_notion: "#{c['notion_code']} · #{c['notion_nom']}".strip,
          title: "#{code} — #{c['notion_nom'] || c['categorie']}",
          split: split,
          scene_key: nil,
          prompt_text: c["consigne_exacte"].presence || c["scene_description"].to_s,
          expected_answer: c["scene_description"],
          pedagogical_intent: "Geste enfant : #{c['dernier_geste_enfant']}",
          available_tools: Array(c["outils_disponibles"]),
          validation_status: "validated",
          validation_passes_count: 1,
          current_version_number: 1,
          metadata: c.slice("scene_description", "ordre_objets", "outils_deja_actifs", "reperes_autorises").merge(
            "paire_id" => c["paire_id"],
            "tour_indice" => c["tour_indice"],
            "categorie" => c["categorie"],
            "etat_visuel_courant" => c["etat_visuel_courant"],
            "dernier_geste_enfant" => c["dernier_geste_enfant"],
            "statut_app" => c["statut_app"],
            "historique_avant_duel" => c["historique_avant_duel"]
          )
        )
        ex.save!
        @counts[:exercises] += 1
      end
    end

    diag_path = @root.join("experiences/07_lora_n01_v4/data/diagnostic_24_v4.json")
    if diag_path.exist?
      raw = JSON.parse(File.read(diag_path))
      rows = raw.is_a?(Array) ? raw : (raw["cas"] || raw["exemples"] || [])
      rows.each_with_index do |c, idx|
        code = c["cas_id"] || c["id"] || format("DIAG-%02d", idx + 1)
        msg_user = Array(c["messages"]).find { |m| m["role"] == "user" }&.dig("content").to_s
        prompt_val = c["consigne_exacte"].presence || c["consigne"].presence || c["prompt"].presence || c["user_prompt"].presence || msg_user.truncate(320).presence || "#{code} — Cas diagnostic N01"
        ex = Exercise.find_or_initialize_by(notion: @n01, code: code)
        ex.assign_attributes(
          internal_ref: c["paire_id"] || code,
          sub_notion: c["notion_code"] || c["categorie"] || "N01",
          title: "#{code} — #{c['categorie'] || c['notion_nom'] || 'Diagnostic 24'}",
          split: "diag_24",
          prompt_text: prompt_val,
          expected_answer: c["attendu"] || c["scene_description"],
          pedagogical_intent: c["dernier_geste_enfant"] || c["objectif"],
          available_tools: Array(c["outils_disponibles"]),
          validation_status: "validated",
          validation_passes_count: 1,
          current_version_number: 1,
          metadata: c.slice("categorie", "paire_id", "notion_code", "dernier_geste_enfant", "statut_app")
        )
        ex.save!
        @counts[:exercises] += 1
      end
    end
  end

  def import_simulated_dialogues!
    files = [
      @root.join("experiences/03_lot_pilote_n01_24/etat_trajectoires_completes.jsonl"),
      @root.join("experiences/03_lot_pilote_n01_24/etat_complement_n01_3.jsonl")
    ]
    exercises_by_ref = @n01.exercises.index_by(&:internal_ref)

    files.each do |file|
      next unless file.exist?
      File.foreach(file) do |line|
        next if line.strip.empty?
        r = JSON.parse(line)
        prov = r["provenance"] || {}
        det = r["controle_deterministe"] || {}
        pro = r["avis_v4_pro"] || {}

        dlg = SimulatedDialogue.find_or_initialize_by(code: r["trajectoire_id"])
        dlg.assign_attributes(
          notion: @n01,
          exercise: exercises_by_ref[r["fiche_initiale"]],
          family: r["famille"],
          sub_notion: "#{r['notion_code']} · #{r['notion_nom']}".strip,
          pair_id: r["paire_id"],
          pair_type: r["type_paire"],
          simulated_error_summary: r["paire_role"],
          initial_prompt: r["consigne_initiale"],
          available_tools: Array(r["outils_disponibles"]),
          generator_model: prov["modele_professeur"] || "gemini-2.5-flash",
          child_model: prov["modele_enfant"] || "gemini-2.5-flash",
          validator_model: prov["modele_verificateur"] || "V4 Pro",
          teacher_isolation_verified: r["etancheite_prof_verifiee"] != false,
          deterministic_verdict: det["verdict_deterministe"] || "PASS",
          deterministic_details: det,
          ai_review_verdict: pro["verdict"] || r["statut_final"],
          ai_review_summary: pro["synthese_pro"],
          ai_review_details: pro,
          final_status: r["statut_final"] || "ACCEPTE",
          ready_for_sft: !!r["pret_pour_sft"],
          outcome_summary: r["dossier_bilan_enfant"] || {},
          turns: Array(r["trace_tours"]),
          attempts_count: (r["nb_tentatives"] || 1).to_i,
          metadata: { "fiche_initiale" => r["fiche_initiale"], "route" => prov["route"], "source_file" => file.relative_path_from(@root).to_s }
        )
        dlg.save!
        @counts[:simulated_dialogues] += 1
      end
    end
  end

  def import_datasets_and_examples!
    v0_train = @root.join("experiences/04_lora_pilote_n01_v0/sft_n01_train_55.jsonl")
    v0_val = @root.join("experiences/04_lora_pilote_n01_v0/sft_n01_val_9.jsonl")
    v2_train = @root.join("experiences/05_lora_n01_v2/sft_n01_v2_train_95.jsonl")
    v2_val = @root.join("experiences/05_lora_n01_v2/sft_n01_v2_val_17.jsonl")
    v3_dir = @root.join("experiences/06_lora_n01_v3/lot_entrainement_v3/final/lot_valide")
    v3_train = v3_dir.join("sft_n01_v3_train_119.jsonl")
    v3_val = v3_dir.join("sft_n01_v3_val_17.jsonl")
    v4_train = @root.join("experiences/07_lora_n01_v4/data/sft_n01_v4_train_119.jsonl")
    v4_val = @root.join("experiences/07_lora_n01_v4/data/sft_n01_v4_val_17.jsonl")
    v5_train = @root.join("experiences/10_lora_n01_v5_e4b/data/sft_n01_v5_train_163.jsonl")

    v5_val = v5_train.dirname.join("sft_n01_v4_val_17.jsonl")

    datasets_spec = [
      {
        code: "N01_V0",
        name: "N01 V0 · Pilote 27 dialogues",
        description: "Premier jeu SFT issu des 27 trajectoires simulées Flash + contrôlées V4 Pro (64 interventions).",
        status: "deprecated",
        train_count: 55, val_count: 9,
        train_sha256: sha_of(v0_train), val_sha256: sha_of(v0_val),
        source_breakdown: { "simulated_flash_pro" => 64 },
        manifest_path: "experiences/04_lora_pilote_n01_v0/manifest_familles_et_splits_n01.json",
        frozen_at: nil
      },
      {
        code: "N01_V2",
        name: "N01 V2 · Contraste gestes + paires ciblées",
        description: "Ajout des paires contrastées validées par V4 Pro pour distinguer l’outil selon le geste exact.",
        status: "deprecated",
        train_count: 95, val_count: 17,
        train_sha256: sha_of(v2_train), val_sha256: sha_of(v2_val),
        source_breakdown: { "simulated_flash_pro" => 55, "targeted_v2" => 40 },
        manifest_path: "experiences/05_lora_n01_v2/plan_splits_et_familles_v2.json",
        frozen_at: nil
      },
      {
        code: "N01_V3",
        name: "N01 V3 · Contrats d’outils renforcés",
        description: "Ajout de 24 exemples ciblés sur le choix d’outil et le diagnostic 36 cas.",
        status: "deprecated",
        train_count: 119, val_count: 17,
        train_sha256: sha_of(v3_train), val_sha256: sha_of(v3_val),
        source_breakdown: { "simulated_flash_pro" => 55, "targeted_v2" => 40, "targeted_v3" => 24 },
        manifest_path: "experiences/06_lora_n01_v3/lot_entrainement_v3/final/lot_valide/manifeste_assemblage_n01_v3.json",
        frozen_at: nil
      },
      {
        code: "N01_V4",
        name: "N01 V4 · Schéma 6 clés (Référence Champion)",
        description: "Schéma JSON structuré 6 clés (constat_geste, obstacle, outil_choisi, parametres_outil, est_demonstration, message_enfant) anti-faux mode toucher. Base figée du Champion Gemma 4 E4B V4 et du Plan B Qwen3.5-4B.",
        status: "frozen",
        train_count: 119, val_count: 17,
        train_sha256: sha_of(v4_train), val_sha256: sha_of(v4_val),
        source_breakdown: { "simulated_flash_pro" => 55, "targeted_v2" => 40, "targeted_v3" => 24 },
        manifest_path: "experiences/07_lora_n01_v4/data/manifest_lot_v4.json",
        frozen_at: nil
      },
      {
        code: "N01_V5",
        name: "N01 V5 · Extension +44 ciblés (Archivé · Surapprentissage)",
        description: "N01 V4 (119) + 44 exemples synthétiques ciblés sur aplomb/inversion/file. Rejeté après EXP-10 : baisse du taux strict 30/40 → 25/40 malgré eval_loss plus bas.",
        status: "deprecated",
        train_count: 163, val_count: 17,
        train_sha256: sha_of(v5_train), val_sha256: sha_of(v5_val),
        source_breakdown: { "v4_base" => 119, "targeted_v5_synthetic" => 44 },
        manifest_path: "experiences/10_lora_n01_v5_e4b/data/manifest_data_v5.json",
        frozen_at: nil
      }
    ]

    @datasets = {}
    datasets_spec.each do |spec|
      ds = DatasetVersion.find_or_initialize_by(code: spec[:code])
      attrs = ds.new_record? ? spec : spec.slice(:train_count, :val_count, :train_sha256, :val_sha256, :source_breakdown, :manifest_path)
      if ds.code == "N01_V4" && ds.description.to_s.include?("(constat_geste, obstacle, outil, message_enfant, action_attendue, prochaine_etape)")
        attrs[:description] = spec.fetch(:description)
      end
      ds.assign_attributes(attrs.merge(notion: @n01))
      ds.save!
      @datasets[spec[:code]] = ds
      @counts[:dataset_versions] += 1
    end

    import_jsonl_examples!(@datasets["N01_V2"], v2_train, "train")
    import_jsonl_examples!(@datasets["N01_V2"], v2_val, "val")
    import_jsonl_examples!(@datasets["N01_V3"], v3_train, "train")
    import_jsonl_examples!(@datasets["N01_V3"], v3_val, "val")
    import_jsonl_examples!(@datasets["N01_V5"], v5_val, "val")
    import_jsonl_examples!(@datasets["N01_V4"], v4_train, "train")
    import_jsonl_examples!(@datasets["N01_V4"], v4_val, "val")
    import_jsonl_examples!(@datasets["N01_V5"], v5_train, "train")
    import_jsonl_examples!(@datasets["N01_V0"], v0_train, "train")
    import_jsonl_examples!(@datasets["N01_V0"], v0_val, "val")
  end

  def import_jsonl_examples!(dataset, path, split)
    dialogues_by_code = @n01.simulated_dialogues.index_by(&:code)
    exercises_by_ref = @n01.exercises.index_by(&:internal_ref)

    imported = Set.new
    File.foreach(path).with_index do |line, idx|
      next if line.strip.empty?
      r = JSON.parse(line)
      code = r["exemple_id"] || "#{dataset.code}_#{split}_#{idx + 1}"
      raise "Exemple répété dans #{path}: #{code}" unless imported.add?(code)
      msgs = Array(r["messages"])
      user_msg = msgs.find { |m| m["role"] == "user" }&.dig("content").to_s
      asst_msg = msgs.find { |m| m["role"] == "assistant" }&.dig("content").to_s
      target = r["cible_structuree"].is_a?(Hash) ? r["cible_structuree"] : (JSON.parse(asst_msg) rescue {})

      prov = if r["source_v5"]
               "targeted_v5_synthetic"
             elsif r["categorie_v3"]
               "targeted_v3"
             elsif r["categorie_v2"]
               "targeted_v2"
             else
               "simulated_flash_pro"
             end

      ex_rec = TrainingExample.find_or_initialize_by(dataset_version: dataset, code: code)
      ex_rec.assign_attributes(
        simulated_dialogue: dialogues_by_code[r["trajectoire_id"]],
        exercise: exercises_by_ref[r["fiche_courante"]] || exercises_by_ref[r["fiche_initiale"]],
        split: split,
        sub_notion: "#{r['notion_code']} · #{r['notion_nom']}".strip,
        family: r["famille_notion"] || r["famille_scene"] || r["source_v5"] || r["famille"],
        coach_role: r["role_coach"],
        phase: r["phase"],
        provenance: prov,
        user_prompt: user_msg,
        target_constat_geste: target["constat_geste"],
        target_obstacle: target["obstacle"],
        target_outil: target["outil_choisi"] || target["outil"] || target["outil_visuel"],
        target_message_enfant: target["message_enfant"] || target["parole_coach"],
        target_action_attendue: target["action_attendue"],
        target_prochaine_etape: target["prochaine_etape"],
        target_raw: target,
        review_status: prov == "targeted_v5_synthetic" ? "flagged" : "verified_v4_pro",
        metadata: ex_rec.metadata.merge(r.slice("trajectoire_id", "fiche_courante", "tracabilite", "scene_id", "source_v5"), "source_file" => path.relative_path_from(@root).to_s)
      )
      ex_rec.restore_review_status! if ex_rec.persisted? && !%w[verified_v4_pro flagged].include?(ex_rec.review_status_in_database)
      ex_rec.save!
      @counts[:training_examples] += 1
    end
    expected = split == "train" ? dataset.train_count : dataset.val_count
    raise "#{dataset.code} #{split}: #{imported.size} exemples pour #{expected} annoncés" unless imported.size == expected
  end

  def import_training_runs_and_models!
    @runs = {}
    @models = {}

    run_specs = [
      {
        code: "EXP-05-V2-E2B", group: "EXP-05", title: "LoRA N01 V2 · Gemma 4 E2B (4-bit)",
        dataset: "N01_V2", manifest: "experiences/05_lora_n01_v2/resultats_entrainement_t4/mekalab-n01-v2-full-c4215903/training_manifest_n01_v2.json",
        model_code: "gemma4-e2b-v2", model_name: "Gemma 4 E2B · LoRA V2", arch: "Gemma 4 E2B", size: "2B", ram: 1.8,
        status: "archived",
        rationale: "Première amélioration sur paires contrastées, mais faux déclenchements fréquents de passer_en_mode_toucher."
      },
      {
        code: "EXP-06-V3-E2B", group: "EXP-06", title: "LoRA N01 V3 · Gemma 4 E2B (4-bit)",
        dataset: "N01_V3", manifest: "experiences/06_lora_n01_v3/lot_entrainement_v3/resultats_t4/mekalab-n01-v3-full-217c4e/training_manifest_n01_v3.json",
        model_code: "gemma4-e2b-v3", model_name: "Gemma 4 E2B · LoRA V3", arch: "Gemma 4 E2B", size: "2B", ram: 1.8,
        status: "archived",
        rationale: "Meilleure discipline sur les outils, dépassé par le schéma 6 clés V4 puis par le saut vers 4B."
      },
      {
        code: "EXP-07-V4-E2B", group: "EXP-07", title: "LoRA N01 V4 · Gemma 4 E2B (6 clés)",
        dataset: "N01_V4", manifest: "experiences/07_lora_n01_v4/resultats_t4/mekalab-n01-v4-b0252c6f/training_manifest_n01_v4.json",
        model_code: "gemma4-e2b-v4", model_name: "Gemma 4 E2B · LoRA V4", arch: "Gemma 4 E2B", size: "2B", ram: 1.8,
        status: "archived",
        rationale: "Le schéma 6 clés élimine la plupart des faux modes toucher, mais la capacité 2B plafonne en précision spatiale face à 4B."
      },
      {
        code: "EXP-08-V4-E4B", group: "EXP-08", title: "LoRA N01 V4 · Gemma 4 E4B (Champion V1)",
        dataset: "N01_V4", manifest: "experiences/08_lora_n01_v4_e4b/resultats_gpu/mekalab-n01-v4e4b-767f6e2a/training_manifest_n01_v4_e4b.json",
        model_code: "gemma4-e4b-v4", model_name: "Gemma 4 E4B · LoRA V4", arch: "Gemma 4 E4B", size: "4B", ram: 3.6,
        status: "champion",
        rationale: "Meilleur taux strict sur les 40 cas réservés (31/40 = 77,5 %), 10/16 paires réussies, 39/40 prise en compte du geste, 0/12 faux mode toucher sur diag-24 et 34–4 contre Gemma 4 E4B de base. Maintenu Champion après rejet de V5."
      },
      {
        code: "EXP-09-QWEN35-08B", group: "EXP-09", title: "LoRA N01 V4 · Qwen3.5 0.8B (16-bit)",
        dataset: "N01_V4", manifest: "experiences/09_lora_n01_v4_qwen35/resultats_gpu/mekalab-n01-qwen35-00302b81/qwen35_08b/training_manifest_qwen35_08b.json",
        model_code: "qwen35-08b-v4", model_name: "Qwen3.5 0.8B · LoRA V4", arch: "Qwen3.5-0.8B", size: "0.8B", ram: 0.7,
        status: "rejected",
        rationale: "Écarté définitivement : plafond < 4B confirmé (18/40 strict, 2/16 paires, 11 phrases en français cassé)."
      },
      {
        code: "EXP-09-QWEN35-2B", group: "EXP-09", title: "LoRA N01 V4 · Qwen3.5 2B (16-bit)",
        dataset: "N01_V4", manifest: "experiences/09_lora_n01_v4_qwen35/resultats_gpu/mekalab-n01-qwen35-00302b81/qwen35_2b/training_manifest_qwen35_2b.json",
        model_code: "qwen35-2b-v4", model_name: "Qwen3.5 2B · LoRA V4", arch: "Qwen3.5-2B", size: "2B", ram: 1.5,
        status: "rejected",
        rationale: "Écarté définitivement : 17/40 strict, 6 inversions spatiales, 6 français cassés, 3 hallucinations de geste."
      },
      {
        code: "EXP-09-QWEN35-4B", group: "EXP-09", title: "LoRA N01 V4 · Qwen3.5 4B (16-bit · Plan B)",
        dataset: "N01_V4", manifest: "experiences/09_lora_n01_v4_qwen35/resultats_gpu/mekalab-n01-qwen35-00302b81/qwen35_4b/training_manifest_qwen35_4b.json",
        model_code: "qwen35-4b-v4", model_name: "Qwen3.5 4B · LoRA V4", arch: "Qwen3.5-4B", size: "4B", ram: 2.8,
        status: "in_review",
        rationale: "Plan B léger (~2,8 Go Q4) : français très naturel (0 français cassé), 22–18 en rang aveugle face à Gemma, mais 5 hallucinations de geste (vs 0 chez Gemma) et 7/16 paires (vs 10/16)."
      },
      {
        code: "EXP-10-V5-E4B", group: "EXP-10", title: "LoRA N01 V5 · Gemma 4 E4B (+44 ciblés)",
        dataset: "N01_V5", manifest: "experiences/10_lora_n01_v5_e4b/resultats_gpu/mekalab-n01-v5e4b-f8d897ed/training_manifest_n01_v5_e4b.json",
        model_code: "gemma4-e4b-v5", model_name: "Gemma 4 E4B · LoRA V5", arch: "Gemma 4 E4B", size: "4B", ram: 3.6,
        status: "rejected",
        rationale: "Rejeté : malgré un eval_loss record (0,3875), 6 bugs ciblés corrigés (dont aplomb RES3-10) et une préférence aveugle 19–13, le taux strict chute 30/40 → 25/40 par surapprentissage de style synthétique."
      }
    ]

    scores = reference_scores
    run_specs.each do |s|
      tm_path = @root.join(s[:manifest])
      tm = JSON.parse(tm_path.read)
      epochs = build_epoch_metrics(tm)

      run = TrainingRun.find_or_initialize_by(code: s[:code])
      run.assign_attributes(
        notion: @n01,
        dataset_version: @datasets[s[:dataset]],
        experiment_group: s[:group],
        title: s[:title],
        base_model: tm["base_model"] || s[:arch],
        quantization: s[:manifest].include?("qwen35") ? "16-bit LoRA (bf16)" : "4-bit QLoRA (nf4)",
        gpu_type: tm.dig("versions_environnement", "gpu_nom"),
        status: "completed",
        epochs_completed: tm["nb_epoques_effectuees"] || epochs.size,
        best_epoch: tm["meilleure_epoque"],
        best_checkpoint: File.basename(tm["best_model_checkpoint"].to_s).presence || "best_checkpoint",
        final_train_loss: tm["train_loss_finale"],
        best_eval_loss: tm["best_eval_loss"],
        duration_seconds: tm["duree_train_s"]&.to_i,
        stop_reason: tm["motif_arret"] || "arret_anticipe",
        reload_verified: tm["rechargement_verifie"] == true,
        hyperparameters: tm["hyperparametres"] || {},
        epoch_metrics: epochs,
        adapter_sha256: tm.dig("poids_adaptateur", "poids_sha256"),
        artifact_location: s[:manifest].sub(%r{/training_manifest.*$}, "/best_checkpoint"),
        guardrail_version: nil,
        notes: s[:rationale],
        started_at: parse_utc(tm["date_utc"]),
        completed_at: parse_utc(tm["date_utc"])
      )
      run.save!
      @runs[s[:code]] = run
      @counts[:training_runs] += 1

      mv = ModelVersion.find_or_initialize_by(code: s[:model_code])
      mv.assign_attributes(
        notion: @n01,
        training_run: run,
        dataset_version: @datasets[s[:dataset]],
        name: s[:model_name],
        architecture: s[:arch],
        size_label: s[:size],
        quantized_ram_gb: s[:ram],
        metrics_summary: mv.metrics_summary.merge(
          "best_eval_loss" => tm["best_eval_loss"], "best_epoch" => tm["meilleure_epoque"],
          "train_loss_finale" => tm["train_loss_finale"], "experiment_group" => s[:group],
          "manifest_path" => s[:manifest]
        ),
        artifact_uri: run.artifact_location
      )
      if mv.new_record?
        mv.status = s[:status]
        mv.decision_rationale = s[:rationale]
      end
      apply_reference_score!(mv, scores[s[:model_code]])
      mv.save!
      @models[s[:model_code]] = mv
      @counts[:model_versions] += 1
    end

    # Baseline Gemma 4 E4B without LoRA (EXP-08 ablation)
    base_mv = ModelVersion.find_or_initialize_by(code: "gemma4-e4b-base")
    base_mv.assign_attributes(
      notion: @n01,
      name: "Gemma 4 E4B · Base (sans LoRA)",
      architecture: "Gemma 4 E4B",
      size_label: "4B",
      quantized_ram_gb: 3.6,
      metrics_summary: base_mv.metrics_summary.merge("experiment_group" => "EXP-08-ABLATION")
    )
    if base_mv.new_record?
      base_mv.status = "baseline"
      base_mv.decision_rationale = "Modèle de base utilisé pour l’ablation EXP-08."
    end
    apply_reference_score!(base_mv, scores.fetch("gemma4-e4b-base"))
    base_mv.save!
    @models["gemma4-e4b-base"] = base_mv
    @counts[:model_versions] += 1
  end

  ABLATION_DIR = "experiences/08_lora_n01_v4_e4b/ablation_base_vs_lora_40/bilan"
  FOUR_WAY_RESULT = "experiences/09_lora_n01_v4_qwen35/duel_aveugle_4voies/bilan/depouillement_4voies_40.json"
  V5_RESULT = "experiences/10_lora_n01_v5_e4b/duel_aveugle_v5_vs_v4/bilan/depouillement_v5_vs_v4_40.json"
  QWEN_DIAGNOSTIC = "experiences/09_lora_n01_v4_qwen35/resultats_gpu/mekalab-n01-qwen35-00302b81/synthese_technique_qwen35_vs_gemma.json"
  V5_DIAGNOSTIC = "experiences/10_lora_n01_v5_e4b/resultats_gpu/mekalab-n01-v5e4b-f8d897ed/synthese_technique_v5_e4b.json"

  def read_result(path)
    JSON.parse(@root.join(path).read)
  end

  def ablation_summary
    sources = %w[res3 duel2].map { |lot| "#{ABLATION_DIR}/depouillement_#{lot}.json" }
    lots = sources.map { |path| read_result(path) }
    scores = %w[LORA_V4_E4B BASE_E4B].index_with do |candidate|
      results = lots.map { |lot| lot.fetch("modeles").fetch(candidate) }
      {
        "total_reussis_40" => results.sum { |row| row.fetch("total_reussis_20") },
        "paires_reussies_16" => results.sum { |row| row.fetch("paires_reussies_8") },
        "geste_40" => results.sum { |row| row.fetch("criteres_20").fetch("geste") }
      }
    end
    preferences = Hash.new(0)
    lots.each do |lot|
      lot.fetch("preferences").fetch("tous_20").each { |label, count| preferences[label] += count }
    end
    { "combine_40" => scores, "preferences_40" => preferences, "sources" => sources }
  end

  def reference_scores
    protocols = [
      [ "EXP-08 · ablation LoRA/base", "DUEL-EXP08-LORA-VS-BASE", ablation_summary, { "gemma4-e4b-base" => "BASE_E4B" } ],
      [ "EXP-09 · comparaison à quatre", "DUEL-EXP09-4WAY-40", read_result(FOUR_WAY_RESULT), {
        "gemma4-e4b-v4" => "Gemma4_E4B_V4", "qwen35-4b-v4" => "Qwen35_4B_V4",
        "qwen35-2b-v4" => "Qwen35_2B_V4", "qwen35-08b-v4" => "Qwen35_08B_V4"
      } ],
      [ "EXP-10 · V5 contre V4", "DUEL-EXP10-V5-VS-V4", read_result(V5_RESULT), { "gemma4-e4b-v5" => "V5_E4B" } ]
    ]
    scores = {}
    protocols.each do |protocol, duel_code, report, labels|
      labels.each do |model_code, label|
        row = report.fetch("combine_40").fetch(label)
        scores[model_code] = row.merge("score_protocol" => protocol, "score_duel_code" => duel_code)
      end
    end
    scores
  end

  def apply_reference_score!(model, row)
    summary = row || {}
    passed = summary["total_reussis_40"]
    pairs = summary["paires_reussies_16"]
    gesture = summary["geste_40"]
    model.assign_attributes(
      strict_passed: passed, strict_total: (40 if passed), strict_pass_rate: (100.0 * passed / 40 if passed),
      pairs_passed: pairs, pairs_total: (16 if pairs), geste_score: (100.0 * gesture / 40 if gesture),
      elo_like_score: nil
    )
    model.metrics_summary = model.metrics_summary.except("score_protocol", "score_duel_code").merge(summary.slice("score_protocol", "score_duel_code"))

    diag_path = model.code == "gemma4-e4b-v5" ? V5_DIAGNOSTIC : QWEN_DIAGNOSTIC
    diagnostic = read_result(diag_path)
    key = model.code.tr("-", "_").delete_suffix("_v4") if model.code.start_with?("qwen")
    diag = model.code == "gemma4-e4b-v5" ? diagnostic : diagnostic[key || model.code.tr("-", "_")]
    count = diag&.dig("diag_24", "toucher_dep_12")
    model.false_touch_rate = (100.0 * count / 12 if count)
    model.metrics_summary = model.metrics_summary.merge("diagnostic_source" => diag_path, "toucher_dep_12" => count) if count
  end

  def build_epoch_metrics(tm)
    raw = Array(tm["pertes_par_epoque"])
    if raw.empty?
      raw = Array(tm["historique_eval_interne"]).map.with_index do |h, idx|
        { "epoque" => h["epoch"]&.to_i || (idx + 1), "eval_loss" => h["eval_loss"] }
      end
    end
    best_ep = tm["meilleure_epoque"]
    raw.map do |ep|
      ep_num = ep["epoque"] || ep["epoch"]
      {
        "epoch" => ep_num,
        "train_loss" => ep["train_loss"] || ep["perte_train"],
        "eval_loss" => ep["eval_loss"] || ep["perte_eval"],
        "is_best" => best_ep.present? && ep_num.to_i == best_ep.to_i
      }
    end
  end

  def import_predictions!
    pred_files = [
      [ "gemma4-e4b-v4", "duel_40", "experiences/08_lora_n01_v4_e4b/duel_aveugle_40/resultats/predictions_duel_40_v4_e4b.json" ],
      [ "gemma4-e4b-base", "duel_40", "experiences/08_lora_n01_v4_e4b/ablation_base_vs_lora_40/resultats/predictions_duel_40_base_e4b.json" ]
    ]
    @models.each do |code, model|
      next unless model.training_run&.experiment_group.in?(%w[EXP-08 EXP-09 EXP-10])
      dir = @root.join(model.training_run.artifact_location).dirname
      Dir[dir.join("*_predictions_*.json")].sort.each do |file|
        benchmark = File.basename(file).split("_predictions_").first
        pred_files << [ code, benchmark, Pathname.new(file).relative_path_from(@root).to_s ]
      end
    end

    exercises_by_code = @n01.exercises.index_by(&:code)

    pred_files.each do |mcode, bench, relpath|
      mv = @models[mcode]
      path = @root.join(relpath)
      raise "Modèle manquant pour #{path}" unless mv
      raw = JSON.parse(File.read(path))
      rows = raw.is_a?(Array) ? raw : (raw["predictions"] || raw["resultats"] || raw["cas"] || [])
      rows.each_with_index do |r, idx|
        ccode = r["duel_id"] || r["cas_id"] || r["exemple_id"] || r["id"] || format("%s-%02d", bench.upcase, idx + 1)
        checks = r.fetch("parse")
        parsed = checks["objet_json"].is_a?(Hash) ? checks["objet_json"] : {}

        pred = ModelPrediction.find_or_initialize_by(model_version: mv, benchmark_name: bench, case_code: ccode)
        pred.assign_attributes(
          exercise: exercises_by_code[ccode],
          sub_notion: r["notion_code"] || r["categorie"],
          prompt_snapshot: r["consigne_exacte"] || r["prompt"] || r["dernier_geste_enfant"],
          constat_geste: parsed["constat_geste"] || r["constat_geste"],
          obstacle: parsed["obstacle"] || r["obstacle"],
          outil: parsed["outil_choisi"] || parsed["outil"],
          message_enfant: parsed["message_enfant"] || r["message_enfant"],
          action_attendue: parsed["action_attendue"] || r["action_attendue"],
          prochaine_etape: parsed["prochaine_etape"] || r["prochaine_etape"],
          raw_output: r.fetch("sortie_brute"),
          auto_checks: checks.except("objet_json").merge(r.slice("exact_obstacle", "exact_outil", "sortie_a_la_limite"), "source_file" => relpath),
          passed_strict: r["reussi_strict"],
          latency_ms: (r["latence_s"] * 1000).round,
          tokens_generated: r["tokens_sortie"]
        )
        pred.save!
        @counts[:model_predictions] += 1
      end
    end
  end

  def import_blind_duels!(include_teacher: true)
    @duels = {}
    exercises_by_code = @n01.exercises.index_by(&:code)

    # 1. EXP-08 Ablation: LoRA V4 E4B vs Base E4B (40 cases)
    @duels["DUEL-EXP08-LORA-VS-BASE"] = import_scored_duel!(
      code: "DUEL-EXP08-LORA-VS-BASE",
      title: "EXP-08 · Ablation LoRA V4 E4B vs Gemma 4 E4B Base (40 cas)",
      description: "Évaluation strictement aveugle sur les 40 cas réservés (20 RES3 + 20 DUEL2) pour mesurer le gain réel du fine-tuning LoRA par rapport au modèle de base.",
      benchmark: "holdout_40",
      model_codes: %w[gemma4-e4b-v4 gemma4-e4b-base],
      conclusion: "Sur les 40 cas de l’ablation, le LoRA réussit 35 cas et la base 28. L’évaluateur préfère le LoRA 34 fois et la base 4 fois, avec une égalité et une double insuffisance.",
      conducted_at: nil,
      summary_stats: ablation_summary,
      parts: [
        [
          @root.join("experiences/08_lora_n01_v4_e4b/ablation_base_vs_lora_40/aveugle_public/grille_aveugle_res3.json"),
          @root.join("experiences/08_lora_n01_v4_e4b/ablation_base_vs_lora_40/aveugle_prive/cle_res3.json"),
          @root.join("experiences/08_lora_n01_v4_e4b/ablation_base_vs_lora_40/aveugle_public/notes_aveugles_res3.json")
        ],
        [
          @root.join("experiences/08_lora_n01_v4_e4b/ablation_base_vs_lora_40/aveugle_public/grille_aveugle_duel2.json"),
          @root.join("experiences/08_lora_n01_v4_e4b/ablation_base_vs_lora_40/aveugle_prive/cle_duel2.json"),
          @root.join("experiences/08_lora_n01_v4_e4b/ablation_base_vs_lora_40/aveugle_public/notes_aveugles_duel2.json")
        ]
      ],
      label_to_model: {
        "LORA_V4_E4B" => "gemma4-e4b-v4", "V4_E4B" => "gemma4-e4b-v4", "LORA_E4B" => "gemma4-e4b-v4", "Gemma4_E4B_V4" => "gemma4-e4b-v4",
        "BASE_E4B" => "gemma4-e4b-base", "Gemma4_E4B_Base" => "gemma4-e4b-base"
      },
      exercises_by_code: exercises_by_code
    )

    # 2. EXP-09 4-Way: Gemma 4 E4B V4 vs Qwen3.5 (4B, 2B, 0.8B) on 40 cases
    dep9 = read_result(FOUR_WAY_RESULT)
    @duels["DUEL-EXP09-4WAY-40"] = import_scored_duel!(
      code: "DUEL-EXP09-4WAY-40",
      title: "EXP-09 · Benchmark aveugle 4 voies : Gemma 4 E4B vs Qwen3.5 (0.8B / 2B / 4B)",
      description: "Comparaison strictement aveugle des 4 modèles entraînés sur le même jeu figé N01 V4 (119/17), sur les 40 cas réservés RES3 + DUEL2.",
      benchmark: "holdout_40",
      model_codes: %w[gemma4-e4b-v4 qwen35-4b-v4 qwen35-2b-v4 qwen35-08b-v4],
      conclusion: "Gemma 4 E4B V4 conserve la tête (31/40 strict, 10/16 paires, 39/40 geste) et reste la base V1. Qwen3.5-4B (30/40, 22–18 h2h, 0 français cassé) est retenu comme Plan B léger. Qwen3.5 0.8B (18/40) et 2B (17/40) sont définitivement écartés.",
      conducted_at: nil,
      summary_stats: dep9.slice("combine_40", "head_to_head_40").merge("sources" => [ FOUR_WAY_RESULT ]),
      parts: [
        [
          @root.join("experiences/09_lora_n01_v4_qwen35/duel_aveugle_4voies/aveugle_public/grille_4voies_res3.json"),
          @root.join("experiences/09_lora_n01_v4_qwen35/duel_aveugle_4voies/aveugle_prive/cle_4voies_res3.json"),
          @root.join("experiences/09_lora_n01_v4_qwen35/duel_aveugle_4voies/aveugle_public/notes_4voies_res3.json")
        ],
        [
          @root.join("experiences/09_lora_n01_v4_qwen35/duel_aveugle_4voies/aveugle_public/grille_4voies_duel2.json"),
          @root.join("experiences/09_lora_n01_v4_qwen35/duel_aveugle_4voies/aveugle_prive/cle_4voies_duel2.json"),
          @root.join("experiences/09_lora_n01_v4_qwen35/duel_aveugle_4voies/aveugle_public/notes_4voies_duel2.json")
        ]
      ],
      label_to_model: {
        "Gemma4_E4B_V4" => "gemma4-e4b-v4",
        "Qwen35_4B_V4" => "qwen35-4b-v4",
        "Qwen35_2B_V4" => "qwen35-2b-v4",
        "Qwen35_08B_V4" => "qwen35-08b-v4"
      },
      exercises_by_code: exercises_by_code
    )

    # 3. EXP-10 V5 vs V4 on 40 cases
    dep10 = read_result(V5_RESULT)
    @duels["DUEL-EXP10-V5-VS-V4"] = import_scored_duel!(
      code: "DUEL-EXP10-V5-VS-V4",
      title: "EXP-10 · Duel aveugle Gemma 4 E4B V5 vs V4 (40 cas)",
      description: "Test d’ajout de 44 exemples ciblés synthétiques (N01 V5 = 163 train) face au Champion V4 (119 train).",
      benchmark: "holdout_40",
      model_codes: %w[gemma4-e4b-v4 gemma4-e4b-v5],
      conclusion: "V5 remporte la préférence stylistique (19–13) et corrige 6 bugs ciblés (dont RES3-10 aplomb), mais régresse en taux de réussite strict (25/40 vs 30/40 pour V4). Décision : V5 rejeté, V4 E4B maintenu Champion.",
      conducted_at: nil,
      summary_stats: dep10.slice("combine_40", "preferences_40").merge("sources" => [ V5_RESULT ]),
      parts: [
        [
          @root.join("experiences/10_lora_n01_v5_e4b/duel_aveugle_v5_vs_v4/aveugle_public/grille_v5_vs_v4_res3.json"),
          @root.join("experiences/10_lora_n01_v5_e4b/duel_aveugle_v5_vs_v4/aveugle_prive/cle_v5_vs_v4_res3.json"),
          @root.join("experiences/10_lora_n01_v5_e4b/duel_aveugle_v5_vs_v4/aveugle_public/notes_v5_vs_v4_res3.json")
        ],
        [
          @root.join("experiences/10_lora_n01_v5_e4b/duel_aveugle_v5_vs_v4/aveugle_public/grille_v5_vs_v4_duel2.json"),
          @root.join("experiences/10_lora_n01_v5_e4b/duel_aveugle_v5_vs_v4/aveugle_prive/cle_v5_vs_v4_duel2.json"),
          @root.join("experiences/10_lora_n01_v5_e4b/duel_aveugle_v5_vs_v4/aveugle_public/notes_v5_vs_v4_duel2.json")
        ]
      ],
      label_to_model: { "V4_E4B" => "gemma4-e4b-v4", "V5_E4B" => "gemma4-e4b-v5" },
      exercises_by_code: exercises_by_code
    )

    # 4. Dedicated Teacher Blind Duel (10 A/B pairs: Gemma 4 E4B V4 vs Qwen3.5-4B V4)
    @duels["DUEL-TEACHER-N01-AB"] = create_teacher_ab_duel! if include_teacher
  end

  def import_scored_duel!(code:, title:, description:, benchmark:, model_codes:, conclusion:, conducted_at:, summary_stats:, parts:, label_to_model:, exercises_by_code:)
    duel = BlindDuel.find_or_initialize_by(code: code)
    duel.assign_attributes(notion: @n01, title: title, description: description, benchmark_name: benchmark,
      model_version_ids: model_codes.map { |c| @models.fetch(c).id }, evaluator_type: "ai_blind", status: "completed",
      summary_stats: summary_stats, conclusion: conclusion, conducted_at: conducted_at)
    duel.save!
    @counts[:blind_duels] += 1

    ballots = {}
    model_labels = summary_stats.fetch("combine_40").keys.index_by do |label|
      @models.fetch(label_to_model.fetch(label)).id
    end
    position = 0
    parts.each do |grid_path, key_path, notes_path|
      rows = JSON.parse(grid_path.read).fetch("cas")
      mapping = JSON.parse(key_path.read).fetch("affectation")
      notes = JSON.parse(notes_path.read).fetch("evaluations").index_by { |ev| ev.fetch("duel_id") }
      rows.each do |c|
        id = c.fetch("duel_id")
        evaluation = notes.fetch(id)
        ranks = evaluation.fetch("rangs", {})
        source_candidates = c["candidats"] || { "A" => c.fetch("candidat_A"), "B" => c.fetch("candidat_B") }
        payloads = source_candidates.transform_values { |candidate| normalize_safe_candidate(candidate) }
        sealed = payloads.keys.index_with { |letter| @models.fetch(label_to_model.fetch(mapping.fetch(id).fetch(letter))).id }
        scores = payloads.keys.index_with do |letter|
          note = evaluation["notes"] ? evaluation["notes"].fetch(letter) : evaluation.fetch("note_#{letter}")
          note = note.merge("rang" => ranks.fetch(letter)) if ranks.any?
          note
        end
        preference = evaluation["preference"] || ranks.select { |_key, rank| rank == 1 }.keys.join(" = ")
        exercise = exercises_by_code[id]
        item = BlindDuelItem.find_or_initialize_by(blind_duel: duel, case_code: id)
        item.assign_attributes(
          exercise: exercise, sub_notion: [ c["notion_code"], c["notion_nom"] ].compact.join(" · "),
          scene_key: exercise&.scene_key, prompt_text: c["consigne_exacte"], child_gesture_summary: c["dernier_geste_enfant"],
          available_tools: Array(c["outils_disponibles"]), candidate_payloads: payloads, sealed_mapping: sealed,
          ai_scores: scores, ai_preference: preference, ai_notes: evaluation["justification"], position: (position += 1)
        )
        item.save!
        raise "Cas répété dans #{code}: #{id}" if ballots.key?(id)
        by_model = item.ai_scores.transform_keys { |letter| model_labels.fetch(item.sealed_mapping.fetch(letter)) }
        preferred = item.ai_preference
        preferred = model_labels.fetch(item.sealed_mapping.fetch(preferred)) if item.sealed_mapping.key?(preferred)
        ballots[id] = { scores: by_model, preference: preferred, pair: c.fetch("paire_id") }
        @counts[:blind_duel_items] += 1
      end
    end
    reconcile_duel!(code, summary_stats, ballots)
    duel
  end

  def reconcile_duel!(code, summary, ballots)
    raise "#{code} : 40 cas distincts attendus" unless ballots.size == 40
    summary.fetch("combine_40").each do |model, reported|
      notes = ballots.transform_values { |b| b.fetch(:scores).fetch(model) }
      success = notes.transform_values do |score|
        %w[geste realisable cherche].all? { |key| score.fetch(key) == true } && score.fetch("bloquants").empty?
      end
      pairs = ballots.select { |_id, b| b[:pair].present? }.group_by { |_id, b| b[:pair] }
      actual = {
        "total_reussis_40" => success.count { |_id, ok| ok },
        "paires_reussies_16" => pairs.count { |_pair, rows| rows.size == 2 && rows.all? { |id, _b| success.fetch(id) } },
        "geste_40" => notes.count { |_id, note| note.fetch("geste") == true }
      }
      actual.each do |metric, value|
        raise "#{code} : #{metric} divergent pour #{model} (#{value} dans les cas, #{reported[metric]} dans le bilan)" unless reported.fetch(metric) == value
      end
    end
    if summary.key?("preferences_40")
      actual = ballots.values.pluck(:preference).tally
      raise "#{code} : préférences différentes des bulletins A/B" unless actual == summary.fetch("preferences_40").reject { |_key, n| n.zero? }
    end
    summary.fetch("head_to_head_40", {}).each do |model, opponents|
      opponents.each do |opponent, reported|
        results = ballots.values.map do |b|
          scores = b.fetch(:scores)
          comparison = scores.fetch(model).fetch("rang") <=> scores.fetch(opponent).fetch("rang")
          { -1 => "gagne", 0 => "egalite", 1 => "perdu" }.fetch(comparison)
        end.tally
        raise "#{code} : rangs divergents pour #{model} / #{opponent}" unless results == reported.reject { |_key, n| n.zero? }
      end
    end
    true
  end

  def refresh_teacher_tool_evidence!
    target = @n01.blind_duels.find_by(code: "DUEL-TEACHER-N01-AB")
    return unless target&.status == "open"
    source = @n01.blind_duels.find_by!(code: "DUEL-EXP09-4WAY-40")
    originals = source.blind_duel_items.index_by(&:case_code)

    target.blind_duel_items.each do |item|
      original = originals[item.case_code]
      next unless original && original.prompt_text == item.prompt_text && original.child_gesture_summary == item.child_gesture_summary

      item.with_lock do
        enriched = item.candidate_payloads.to_h do |letter, payload|
          source_letter = original.sealed_mapping.key(item.sealed_mapping[letter])
          archived = original.candidate_payloads.fetch(source_letter, {})
          same_response = payload["message_enfant"].present? && archived.slice(*payload.keys) == payload
          evidence = same_response ? archived.slice("executable_auto", "effet_reel_app") : {}
          [letter, evidence.merge(payload)]
        end
        item.update!(candidate_payloads: enriched) if enriched != item.candidate_payloads
      end
    end
  end

  def create_teacher_ab_duel!
    source_duel = @duels["DUEL-EXP09-4WAY-40"]
    gemma_id = @models["gemma4-e4b-v4"]&.id
    qwen_id = @models["qwen35-4b-v4"]&.id

    duel = BlindDuel.find_or_initialize_by(code: "DUEL-TEACHER-N01-AB")
    if duel.persisted?
      refresh_teacher_tool_evidence!
      return duel
    end
    duel.assign_attributes(
      notion: @n01,
      title: "Duel enseignant aveugle N01 · Champion vs Plan B (10 paires)",
      description: "Arbitrage humain 100 % aveugle par nos enseignants CI entre deux versions candidates 4B sur 10 cas variés de N01. L’ordre A/B est permuté et la clé est scellée côté serveur.",
      benchmark_name: "teacher_blind_10",
      model_version_ids: [ gemma_id, qwen_id ].compact,
      evaluator_type: "teacher_blind",
      status: "open",
      summary_stats: { "total_cases" => 10, "mode" => "aveugle_enseignant" },
      conclusion: "En cours d’évaluation par les enseignants CI.",
      conducted_at: Time.current
    )
    duel.save!
    @counts[:blind_duels] += 1

    if source_duel
      selected = source_duel.blind_duel_items.limit(10)
      selected.each_with_index do |src, idx|
        g_letter = src.sealed_mapping.key(gemma_id)
        q_letter = src.sealed_mapping.key(qwen_id)
        next unless g_letter && q_letter

        swap = SecureRandom.random_number(2) == 1
        letter_a_src = swap ? q_letter : g_letter
        letter_b_src = swap ? g_letter : q_letter
        model_a_id = swap ? qwen_id : gemma_id
        model_b_id = swap ? gemma_id : qwen_id

        item = BlindDuelItem.find_or_initialize_by(blind_duel: duel, case_code: src.case_code)
        item.assign_attributes(
          exercise: src.exercise,
          sub_notion: src.sub_notion,
          scene_key: src.scene_key,
          prompt_text: src.prompt_text,
          child_gesture_summary: src.child_gesture_summary,
          available_tools: src.available_tools,
          candidate_payloads: {
            "A" => (src.candidate_payloads[letter_a_src] || {}).slice(*BlindDuelItem::SAFE_CANDIDATE_KEYS),
            "B" => (src.candidate_payloads[letter_b_src] || {}).slice(*BlindDuelItem::SAFE_CANDIDATE_KEYS)
          },
          sealed_mapping: { "A" => model_a_id, "B" => model_b_id },
          position: idx + 1
        )
        item.save!
        @counts[:blind_duel_items] += 1
      end
    end

    duel
  end

  def seed_starter_missions_and_sample_reviews!
    key_exercises = @n01.exercises.where(split: "train").order(:code).limit(12)
    v4_examples = @datasets["N01_V4"].training_examples.where(split: "train").where.not(simulated_dialogue_id: nil).order(:code).limit(8)
    teacher_duel = @duels["DUEL-TEACHER-N01-AB"]
    duel_items = teacher_duel ? teacher_duel.blind_duel_items.order(:position).limit(10) : []

    m1 = Mission.find_or_initialize_by(code: "MIS-N01-EX")
    m1.assign_attributes(
      notion: @n01,
      created_by: @users[:admin],
      title: "Relire les 12 exercices clés de N01 (Espace)",
      description: "Vérifie exactement ce que voit un enfant de CI : clarté de la consigne, fidélité du dessin SVG et unicité de la réponse attendue.",
      mission_type: "review_exercises",
      status: "active",
      due_at: 2.days.from_now,
      estimated_minutes: 25,
      target_item_ids: key_exercises.pluck(:id),
      guidelines: "Signale toute ambiguïté visuelle ou vocabulaire trop complexe pour un élève de 6 ans.",
      position: 2
    )
    m1.save!

    m2 = Mission.find_or_initialize_by(code: "MIS-N01-AIDE")
    m2.assign_attributes(
      notion: @n01,
      created_by: @users[:admin],
      title: "Comment aiderais-tu cet enfant ? (8 situations N01)",
      description: "Donne d’abord tes propres mots et l’outil que tu choisirais face au geste de l’enfant, puis découvre la réponse de Mekalio pour décider de la garder, la reformuler ou la remplacer.",
      mission_type: "spontaneous_help",
      status: "active",
      due_at: 3.days.from_now,
      estimated_minutes: 20,
      target_item_ids: v4_examples.pluck(:id),
      guidelines: "Réponse spontanée verrouillée avant révélation pour éviter tout biais d’ancrage.",
      position: 3
    )
    m2.save!

    m3 = Mission.find_or_initialize_by(code: "MIS-N01-DUEL")
    m3.assign_attributes(
      notion: @n01,
      blind_duel: teacher_duel,
      created_by: @users[:admin],
      title: "Comparer deux coachs à l’aveugle · N01 Espace",
      description: "Lis la scène, le dernier geste de l’enfant et deux aides anonymes A et B. Note si chaque aide tient compte du geste, est réalisable à l’écran et laisse l’enfant chercher.",
      mission_type: "blind_duel",
      status: "active",
      due_at: 18.hours.from_now,
      estimated_minutes: 18,
      target_item_ids: duel_items.pluck(:id),
      guidelines: "Identité des modèles masquée. Ne jamais favoriser une réponse qui souffle la bonne réponse à l’enfant.",
      position: 1
    )
    m3.save!

    @counts[:missions] = Mission.count

    # Assign all 3 missions to Awa, Koffi, and Admin (so Admin can test Expert mode too!)
    [ m3, m1, m2 ].each do |mission|
      [ @users[:awa], @users[:koffi], @users[:admin] ].each do |u|
        ma = MissionAssignment.find_or_initialize_by(mission: mission, user: u)
        ma.assign_attributes(assigned_by: @users[:admin], total_items_count: mission.item_count)
        ma.save!
      end
    end

    # Pre-populate a few realistic submitted reviews for Awa so progress & dashboards look alive immediately
    seed_awa_sample_progress!(m1, m2, m3, key_exercises, v4_examples, duel_items)
  end

  def seed_awa_sample_progress!(m1, m2, m3, key_exercises, v4_examples, duel_items)
    # 3 blind duel reviews by Awa
    ma3 = MissionAssignment.find_by!(mission: m3, user: @users[:awa])
    duel_items.first(3).each_with_index do |item, idx|
      tr = TeacherReview.find_or_initialize_by(mission_assignment: ma3, item_key: "duel_item_#{item.id}")
      next unless tr.new_record?
      tr.assign_attributes(
        mission: m3,
        user: @users[:awa],
        origin: "demo",
        review_type: "blind_duel",
        blind_duel_item: item,
        exercise: item.exercise,
        status: "submitted",
        duration_seconds: 95 + (idx * 18),
        submitted_at: (4 - idx).hours.ago,
        payload: {
          "scores_a" => { "geste" => 5, "realisable" => 5, "cherche" => 4 },
          "scores_b" => { "geste" => 4, "realisable" => 4, "cherche" => 4 },
          "flags_a" => [],
          "flags_b" => idx == 1 ? [ "incoherence_outil_parole" ] : [],
          "preference" => idx == 2 ? "B" : "A",
          "blind_note" => idx == 1 ? "A colle exactement au geste observé sans souffler la réponse. B mentionne un repère absent de la consigne." : "Les deux aides sont courtes et bienveillantes, légère préférence pour la formulation la plus directe."
        }
      )
      tr.save!
    end
    ma3.recalculate_progress!

    # 4 exercise reviews by Awa
    ma1 = MissionAssignment.find_by!(mission: m1, user: @users[:awa])
    key_exercises.first(4).each_with_index do |ex, idx|
      tr = TeacherReview.find_or_initialize_by(mission_assignment: ma1, item_key: "exercise_#{ex.id}")
      next unless tr.new_record?
      tr.assign_attributes(
        mission: m1,
        user: @users[:awa],
        origin: "demo",
        review_type: "exercise_review",
        exercise: ex,
        status: "submitted",
        duration_seconds: 70 + (idx * 12),
        submitted_at: (20 - idx).hours.ago,
        payload: {
          "clarity" => 5,
          "drawing" => idx == 2 ? 4 : 5,
          "difficulty" => "juste",
          "verdict" => "valide",
          "comment" => "Consigne très claire pour une classe de CI, le dessin permet de distinguer tout de suite l’objet cible."
        }
      )
      tr.save!
    end
    ma1.recalculate_progress!

    # 2 spontaneous help reviews by Awa (demonstrating Step 1 locked BEFORE Step 2 reveal!)
    ma2 = MissionAssignment.find_by!(mission: m2, user: @users[:awa])
    v4_examples.first(2).each_with_index do |ex, idx|
      tr = TeacherReview.find_or_initialize_by(mission_assignment: ma2, item_key: "example_#{ex.id}")
      next unless tr.new_record?
      tr.assign_attributes(
        mission: m2,
        user: @users[:awa],
        origin: "demo",
        review_type: "spontaneous_help",
        training_example: ex,
        exercise: ex.exercise,
        status: "submitted",
        duration_seconds: 130,
        submitted_at: (10 - idx).hours.ago,
        payload: {
          "spontaneous_tool" => ex.target_outil || "surligner_zone",
          "spontaneous_message" => "Regarde bien où se trouve le plateau de la table, puis cherche juste en dessous entre les pieds.",
          "spontaneous_next_exercise" => "Refaire avec un autre objet sous la table puis sur la table.",
          "spontaneous_locked_at" => (10 - idx).hours.ago.iso8601,
          "decision" => idx == 0 ? "garder" : "reformuler",
          "revised_message" => idx == 0 ? nil : "Tu as touché à côté de la table. Regarde bien sous le plateau, entre les pieds.",
          "comment" => idx == 0 ? "L’indice de Mekalio est concis et laisse l’enfant chercher." : "Reformulation légèrement plus douce pour un élève timide."
        }
      )
      tr.save!
    end
    ma2.recalculate_progress!

    @counts[:teacher_reviews] = TeacherReview.count
  end

  def record_import_batch!
    ImportBatch.create!(
      user: @users[:admin],
      source: "cli_rake",
      bundle_name: "Import initial meka_01 (Programme CI + N01 + EXP-00..10)",
      payload_sha256: Digest::SHA256.hexdigest(@counts.sort.to_json),
      status: "completed",
      counts: @counts,
      log_summary: "Import complet et idempotent des données réelles de meka_01 : 22 notions CI Maths (+ Lecture, Critical Thinking, CP2, CE1), exercices N01 + réserves RES3/DUEL2/diag-24, 27 dialogues simulés Flash/Pro, datasets V0..V5, runs EXP-05..10, modèles et duels aveugles.",
      imported_at: Time.current
    )
  end

  def extract_js_object(path)
    # Safely evaluate data_n01.js via Node to dump clean JSON
    json_str = IO.popen([ "node", "-e", "const window = {}; require(#{path.to_s.to_json}); console.log(JSON.stringify(window.MEKALIO_N01_DATA));" ], &:read)
    JSON.parse(json_str)
  rescue StandardError => e
    Rails.logger.warn("Impossible de parser #{path}: #{e.message}")
    {}
  end

  def sha_of(path)
    return nil unless path.exist?
    Digest::SHA256.file(path).hexdigest
  end

  def parse_utc(str)
    return nil if str.blank?
    Time.iso8601(str)
  rescue ArgumentError
    nil
  end

  def normalize_safe_candidate(cand)
    return {} unless cand.is_a?(Hash)
    {
      "effet_reel_app" => cand["effet_reel_app"],
      "executable_auto" => cand["executable_auto"],
      "outil" => cand["outil"].presence || cand["outil_choisi"],
      "parametres_outil" => cand["parametres_outil"],
      "est_demonstration" => cand["est_demonstration"],
      "message_enfant" => cand["message_enfant"],
      "action_attendue" => cand["action_attendue"],
      "prochaine_etape" => cand["prochaine_etape"]
    }.compact
  end

  def infer_scene_key(notion_code)
    case notion_code.to_s
    when /[MN]01\.1/ then "ENT_01a"
    when /[MN]01\.2/ then "ENT_07a"
    when /[MN]01\.3/ then "ENT_04a_trait"
    when /[MN]01\.4/ then "ENT_05b"
    when /[MN]01\.5/ then "ENT_08bc"
    when /[MN]01\.6/ then "ENT_09b"
    when /[MN]01\.7/ then "ENT_11c"
    when /[MN]01\.8/ then "ENT_15b"
    when /[MN]01\.9/ then "ENT_16a"
    else "ENT_01a"
    end
  end
end
