require "json"

class Exp12ScenesImporter
  EXP12_DIR = Pathname("/Users/ericdegboe/Documents/Projects/Believe/Model_Meka/meka_01/experiences/12_maths_ci_v2_outils")
  SCENES_DIR = EXP12_DIR.join("scenes")
  DEFAULT_PLAN_PATH = EXP12_DIR.join("plan_situations_v2.json")
  DEFAULT_SCENES_PATH = SCENES_DIR.join("mathematiques_m02_m22.jsonl").to_s
  DEFAULT_SCENES_PATHS = [
    SCENES_DIR.join("mathematiques_m02_m22.jsonl").to_s,
    SCENES_DIR.join("lecture_l01_l12.jsonl").to_s,
    SCENES_DIR.join("pensee_critique_pc01_pc12.jsonl").to_s
  ].freeze

  # 30 scènes spatiales paramétriques (scene_spatiale) couvrant les 64 cas M01 sans visuel (diag_24, holdout_duel2, holdout_res3)
  M01_SPATIAL_SCENES = {
    "DG-N01" => {
      scene_key: "M01_DG_01",
      title: "Napperon, théière et sachet à gauche",
      state: { layout: "surface", support_style: "mat", support_label: "Napperon", title: "M01 · Sur le napperon, à gauche de la théière",
        items: [ { x: 144, y: 138, label: "Sachet ?", bg: "#FEF3C7", stroke: "#D97706", dashed: true }, { x: 236, y: 138, label: "Théière", bg: "#DBEAFE", stroke: "#1D4ED8" } ] }
    },
    "DG-N02" => {
      scene_key: "M01_DG_02",
      title: "Pré, mare et mouton en dehors",
      state: { layout: "zone", title: "M01 · Dans le pré, en dehors de la mare",
        zones: [ { shape: "rect", label: "Pré", x: 200, y: 120, rx: 150, ry: 66, fill: "#ECFDF5", stroke: "#15803D" },
                 { shape: "ellipse", label: "Mare", x: 248, y: 128, rx: 64, ry: 38, fill: "#DBEAFE", stroke: "#1D4ED8" } ],
        items: [ { x: 112, y: 128, label: "Mouton ?", bg: "#FEF3C7", stroke: "#D97706", dashed: true } ] }
    },
    "DG-N03" => {
      scene_key: "M01_DG_03",
      title: "Montgolfière au-dessus de la colline",
      state: { layout: "surface", support_style: "hill", support_label: "Colline", title: "M01 · Au-dessus de la colline (avec du ciel entre)",
        items: [ { x: 200, y: 66, label: "Montgolfière ?", bg: "#FEF3C7", stroke: "#D97706", dashed: true } ] }
    },
    "V3-P01" => {
      scene_key: "M01_V3_P01",
      title: "Coquillage à gauche du pot",
      state: { layout: "row", direction: "none", title: "M01 · À gauche du pot",
        items: [ { x: 128, y: 126, label: "Coquillage ?", bg: "#FEF3C7", stroke: "#D97706", dashed: true }, { x: 224, y: 126, label: "Pot", ref: true } ] }
    },
    "V3-P04" => {
      scene_key: "M01_V3_P04",
      title: "Graine dans la corde, hors de la natte",
      state: { layout: "zone", title: "M01 · Dans la corde, en dehors de la natte",
        zones: [ { shape: "ellipse", label: "Corde", x: 200, y: 120, rx: 146, ry: 64, fill: "#FFFBEB", stroke: "#B45309", dashed: true },
                 { shape: "rect", label: "Natte", x: 246, y: 126, rx: 58, ry: 34, fill: "#FEE2E2", stroke: "#DC2626" } ],
        items: [ { x: 124, y: 126, label: "Graine ?", icon: "graine" } ] }
    },
    "V3-P05" => {
      scene_key: "M01_V3_P05",
      title: "Fanion au-dessous de la corde",
      state: { layout: "surface", support_style: "rope", support_label: "Corde", title: "M01 · Au-dessous de la corde (avec espace)",
        items: [ { x: 200, y: 156, label: "Drapeau ?", bg: "#FEF3C7", stroke: "#D97706", dashed: true } ] }
    },
    "DUEL2-01" => {
      scene_key: "M01_DUEL2_01",
      title: "Grenouille à l’extérieur de la mare",
      state: { layout: "zone", title: "M01 · À l’extérieur de la mare",
        zones: [ { shape: "ellipse", label: "Mare", x: 174, y: 122, rx: 94, ry: 54, fill: "#DBEAFE", stroke: "#1D4ED8" } ],
        items: [ { x: 320, y: 124, label: "Grenouille ?", bg: "#DCFCE7", stroke: "#15803D", dashed: true } ] }
    },
    "DUEL2-02" => {
      scene_key: "M01_DUEL2_02",
      title: "Soleil au-dessus du toit",
      state: { layout: "surface", support_style: "table", support_label: "Toit", title: "M01 · Au-dessus du toit (avec espace)",
        items: [ { x: 200, y: 64, label: "Soleil ?", bg: "#FEF3C7", stroke: "#D97706", dashed: true } ] }
    },
    "DUEL2-03" => {
      scene_key: "M01_DUEL2_03",
      title: "Grille 3×3 · Colonne de droite, entre tasse et livre",
      state: { layout: "grid", title: "M01 · Colonne de droite, entre la tasse et le livre", highlight_col: 2,
        cells: [ { col: 2, row: 0, label: "Tasse", ref: true }, { col: 2, row: 1, label: "Objet ?" }, { col: 2, row: 2, label: "Livre", ref: true }, { col: 0, row: 1, label: "Bol" } ] }
    },
    "DUEL2-04" => {
      scene_key: "M01_DUEL2_04",
      title: "Pion jaune dans l’enclos du bas",
      state: { layout: "zone", title: "M01 · Dans l’enclos du bas",
        zones: [ { shape: "rect", label: "Enclos du haut", x: 200, y: 74, rx: 112, ry: 28, fill: "#F8FAFC", stroke: "#64748B" },
                 { shape: "rect", label: "Enclos du bas", x: 200, y: 154, rx: 112, ry: 30, fill: "#ECFDF5", stroke: "#059669" } ],
        items: [ { x: 200, y: 162, label: "Pion ?", bg: "#FEF3C7", stroke: "#D97706", dashed: true } ] }
    },
    "DUEL2-05" => {
      scene_key: "M01_DUEL2_05",
      title: "Sous le pont",
      state: { layout: "surface", support_style: "bridge", support_label: "Pont", title: "M01 · Ce qui est sous le pont",
        items: [ { x: 200, y: 82, label: "Chapeau" }, { x: 200, y: 174, label: "Bateau ?", bg: "#DBEAFE", stroke: "#1D4ED8" }, { x: 344, y: 174, label: "Caillou", icon: "caillou" } ] }
    },
    "DUEL2-06" => {
      scene_key: "M01_DUEL2_06",
      title: "Enfants à vélo vers l’école à gauche",
      state: { layout: "row", direction: "left", destination_label: "École ←", title: "M01 · Juste après dans la file vers l’école",
        items: [ { label: "Awa" }, { label: "Sami", ref: true }, { label: "Koffi" }, { label: "Lili" } ] }
    },
    "DUEL2-07" => {
      scene_key: "M01_DUEL2_07",
      title: "Le plus près du puits",
      state: { layout: "distance", title: "M01 · Le plus près du puits",
        ref: { label: "Puits", x: 70, y: 124 },
        items: [ { x: 162, y: 124, label: "Seau" }, { x: 256, y: 124, label: "Bol" }, { x: 342, y: 124, label: "Cahier", icon: "cahier" } ] }
    },
    "DUEL2-08" => {
      scene_key: "M01_DUEL2_08",
      title: "Entre le manguier et le baobab",
      state: { layout: "row", direction: "none", title: "M01 · Entre le manguier et le baobab",
        items: [ { label: "Manguier", ref: true }, { label: "Calebasse" }, { label: "Baobab", ref: true }, { label: "Seau" } ] }
    },
    "DUEL2-09" => {
      scene_key: "M01_DUEL2_09",
      title: "Sous le lit",
      state: { layout: "surface", support_style: "table", support_label: "Lit", title: "M01 · L’objet sous le lit", show_aplomb: true,
        items: [ { x: 200, y: 88, label: "Livre" }, { x: 200, y: 166, label: "Sandale" }, { x: 344, y: 166, label: "Ballon" } ] }
    },
    "DUEL2-10" => {
      scene_key: "M01_DUEL2_10",
      title: "Caisse tout en haut de la pile",
      state: { layout: "vertical", title: "M01 · Tout en haut de la pile",
        items: [ { y: 66, label: "Caisse haut", bg: "#FEF3C7", stroke: "#D97706" }, { y: 116, label: "Caisse milieu" }, { y: 166, label: "Caisse bas" } ] }
    },
    "DUEL2-11" => {
      scene_key: "M01_DUEL2_11",
      title: "Le plus près de la berge",
      state: { layout: "distance", title: "M01 · Le plus près de la berge",
        ref: { label: "Berge", x: 70, y: 124 },
        items: [ { x: 164, y: 124, label: "Pirogue" }, { x: 262, y: 124, label: "Canard" }, { x: 346, y: 124, label: "Roseau" } ] }
    },
    "DUEL2-12" => {
      scene_key: "M01_DUEL2_12",
      title: "Camions montant vers le pont en haut",
      state: { layout: "vertical", arrow_up: true, title: "M01 · Camions montant vers le pont (devant)",
        items: [ { y: 64, label: "Pont ↑", ref: true }, { y: 112, label: "Camion 1" }, { y: 162, label: "Camion 2" } ] }
    },
    "RES3-01" => {
      scene_key: "M01_RES3_01",
      title: "Partie la plus basse du toboggan",
      state: { layout: "vertical", slope: true, title: "M01 · Partie la plus basse du toboggan",
        items: [ { x: 100, y: 74, label: "Haut" }, { x: 200, y: 124, label: "Milieu" }, { x: 306, y: 172, label: "Pastille ?", bg: "#FEF3C7", stroke: "#D97706", dashed: true } ] }
    },
    "RES3-02" => {
      scene_key: "M01_RES3_02",
      title: "Près du tambour, à l’intérieur du tapis",
      state: { layout: "zone", title: "M01 · Près du tambour, dans le tapis",
        zones: [ { shape: "rect", label: "Tapis", x: 200, y: 122, rx: 142, ry: 58, fill: "#FFFBEB", stroke: "#D97706" } ],
        items: [ { x: 130, y: 126, label: "Tambour", bg: "#DBEAFE", stroke: "#1D4ED8" }, { x: 204, y: 126, label: "Pince ?", bg: "#FEF3C7", stroke: "#D97706", dashed: true } ] }
    },
    "RES3-03" => {
      scene_key: "M01_RES3_03",
      title: "Rideau à gauche de la fenêtre ouverte",
      state: { layout: "row", direction: "none", title: "M01 · À gauche de la fenêtre ouverte",
        items: [ { x: 138, y: 124, label: "Rideau G" }, { x: 238, y: 124, label: "Fenêtre", ref: true }, { x: 334, y: 124, label: "Rideau D" } ] }
    },
    "RES3-04" => {
      scene_key: "M01_RES3_04",
      title: "Fanal suspendu au-dessus de la passerelle",
      state: { layout: "surface", support_style: "bridge", support_label: "Passerelle", title: "M01 · Fanal au-dessus de la passerelle (avec espace)",
        items: [ { x: 200, y: 66, label: "Fanal", bg: "#FEF3C7", stroke: "#D97706" }, { x: 200, y: 174, label: "Gourde" } ] }
    },
    "RES3-05" => {
      scene_key: "M01_RES3_05",
      title: "Bandeau à pois entre deux barres noires",
      state: { layout: "row", direction: "none", title: "M01 · Motif entre les deux barres noires",
        items: [ { x: 74, label: "Étoile", icon: "etoile" }, { x: 142, bar: true }, { x: 200, label: "Pois", icon: "bille" }, { x: 258, bar: true }, { x: 326, label: "Carré", icon: "carre" } ] }
    },
    "RES3-06" => {
      scene_key: "M01_RES3_06",
      title: "Piste des vélos · Juste avant Lili",
      state: { layout: "row", direction: "right", destination_label: "Arrivée →", title: "M01 · Piste des vélos (juste avant Lili)",
        items: [ { label: "Moussa" }, { label: "Lili", ref: true }, { label: "Sami" }, { label: "Awa" } ] }
    },
    "RES3-07" => {
      scene_key: "M01_RES3_07",
      title: "Rond entièrement en dehors du drapeau carré",
      state: { layout: "zone", title: "M01 · Entièrement en dehors du drapeau carré",
        zones: [ { shape: "rect", label: "Drapeau carré", x: 176, y: 120, rx: 82, ry: 52, fill: "#EFF6FF", stroke: "#2563EB" } ],
        items: [ { x: 176, y: 126, label: "Dedans", icon: "bille" }, { x: 258, y: 126, label: "Bord", icon: "jeton" }, { x: 332, y: 126, label: "Dehors", icon: "bouton" } ] }
    },
    "RES3-08" => {
      scene_key: "M01_RES3_08",
      title: "Rangée du milieu · Juste à gauche du peigne",
      state: { layout: "grid", title: "M01 · Rangée du milieu, à gauche du peigne", highlight_row: 1,
        cells: [ { col: 0, row: 1, label: "Savon" }, { col: 1, row: 1, label: "Peigne", ref: true }, { col: 2, row: 1, label: "Brosse" }, { col: 1, row: 0, label: "Tasse" } ] }
    },
    "RES3-09" => {
      scene_key: "M01_RES3_09",
      title: "Bouton sur le bord de la poche",
      state: { layout: "zone", title: "M01 · Bouton sur le bord de la poche",
        zones: [ { shape: "rect", label: "Poche", x: 200, y: 122, rx: 94, ry: 52, fill: "#FEF3C7", stroke: "#B45309" } ],
        items: [ { x: 200, y: 124, label: "Dedans", icon: "bouton" }, { x: 294, y: 124, label: "Bord", icon: "bouton" }, { x: 350, y: 124, label: "Dehors", icon: "bouton" } ] }
    },
    "RES3-10" => {
      scene_key: "M01_RES3_10",
      title: "Tableau en dessous du crochet sans le toucher",
      state: { layout: "surface", support_style: "hook", support_label: "Crochet", title: "M01 · En dessous du crochet sans le toucher",
        items: [ { x: 200, y: 146, label: "Tableau", bg: "#DBEAFE", stroke: "#1D4ED8" }, { x: 320, y: 146, label: "Cahier", icon: "cahier" } ] }
    },
    "RES3-11" => {
      scene_key: "M01_RES3_11",
      title: "File depuis la porte · Juste après le renard",
      state: { layout: "row", direction: "right", destination_label: "Depuis la porte →", title: "M01 · Juste après le renard",
        items: [ { label: "Porte", ref: true }, { label: "Renard", ref: true }, { label: "Lapin" }, { label: "Poule" } ] }
    },
    "RES3-12" => {
      scene_key: "M01_RES3_12",
      title: "Panier fixé le plus bas",
      state: { layout: "vertical", title: "M01 · Le panier fixé le plus bas",
        items: [ { y: 66, label: "Panier haut" }, { y: 118, label: "Panier milieu" }, { y: 170, label: "Panier bas", bg: "#DCFCE7", stroke: "#15803D" } ] }
    }
  }.freeze

  def initialize(scenes_path: nil, scenes_paths: nil, plan_path: DEFAULT_PLAN_PATH)
    @scenes_paths = if scenes_paths
      Array(scenes_paths).map { |p| Pathname(p) }
    elsif scenes_path
      [ Pathname(scenes_path) ]
    else
      DEFAULT_SCENES_PATHS.map { |p| Pathname(p) }.select(&:exist?)
    end
    @plan_path = plan_path ? Pathname(plan_path) : nil
    @plan_by_scene = load_plan_by_scene
  end

  def run!
    raise ArgumentError, "Aucun fichier scènes EXP-12 trouvé." if @scenes_paths.empty?

    counts = { m01_linked: 0, exp12_upserted: 0, contrast_pairs: 0, units_touched: 0, files_imported: 0, stale_removed: 0 }
    units = Set.new
    active_v2_codes = Set.new

    ApplicationRecord.transaction do
      counts[:m01_linked] = link_m01_spatial_scenes!
      units << "M01" if counts[:m01_linked] > 0

      @scenes_paths.each do |path|
        raise ArgumentError, "Fichier scènes EXP-12 introuvable : #{path}" unless path.exist?
        counts[:files_imported] += 1

        path.read(encoding: "UTF-8").each_line do |line|
          next if line.strip.empty?
          scene = JSON.parse(line)
          notion = find_ci_notion!(scene.fetch("unit"))
          units << notion.code

          if scene["contrast_pair"].is_a?(Hash) && %w[validation test].include?(scene["split"])
            %w[A B].each do |slot|
              ex = upsert_contrast_pair_card!(notion, scene, slot)
              active_v2_codes << ex.code
              counts[:exp12_upserted] += 1
            end
            counts[:contrast_pairs] += 1
            ex_t = upsert_v2_card!(notion, scene, "transfer")
            active_v2_codes << ex_t.code
            counts[:exp12_upserted] += 1
          else
            %w[initial transfer].each do |phase|
              ex = upsert_v2_card!(notion, scene, phase)
              active_v2_codes << ex.code
              counts[:exp12_upserted] += 1
            end
          end
        end
      end

      # Nettoie d'éventuelles anciennes cartes CI-SYN-V2-* remplacées (jamais CI-SYN-V1-* ni M01)
      if @scenes_paths.size == DEFAULT_SCENES_PATHS.size
        stale = Exercise.where("code LIKE ?", "CI-SYN-V2-%").where.not(code: active_v2_codes.to_a)
        counts[:stale_removed] = stale.count
        stale.destroy_all
      end
      counts[:units_touched] = units.size
    end

    counts
  end

  private

  def load_plan_by_scene
    return {} unless @plan_path&.exist?
    data = JSON.parse(@plan_path.read(encoding: "UTF-8"))
    data.is_a?(Hash) ? (data["scenes"] || data) : {}
  rescue JSON::ParserError
    {}
  end

  def find_ci_notion!(code)
    scope = Notion.joins(chapter: %i[grade_level subject]).where(
      code: code,
      grade_levels: { code: "CI" }
    )
    if code.start_with?("PC")
      scope.find_by!(subjects: { code: "critical_thinking" }, chapters: { code: "PENSEE-CRITIQUE-CI" })
    elsif code.start_with?("L")
      scope.find_by!(subjects: { code: "lecture" }, chapters: { code: "LECTURE-CI" })
    else
      scope.find_by!(subjects: { code: "maths" })
    end
  end

  def link_m01_spatial_scenes!
    m01 = find_ci_notion!("M01")
    linked = 0
    m01.exercises.find_each do |exercise|
      next if exercise.scene_key.present? && SceneLibrary::M01_TITLES.key?(exercise.scene_key)

      prefix = M01_SPATIAL_SCENES.keys.find { |k| exercise.code.start_with?(k) }
      next unless prefix

      spec = M01_SPATIAL_SCENES.fetch(prefix)
      new_meta = exercise.metadata.merge(
        "tool_id" => "scene_spatiale",
        "tool_state" => spec.fetch(:state),
        "scene_title" => spec.fetch(:title)
      )
      exercise.update!(scene_key: spec.fetch(:scene_key), metadata: new_meta)
      linked += 1
    end
    linked
  end

  def planned_profiles_for(scene)
    entry = @plan_by_scene[scene.fetch("id")]
    if entry.is_a?(Hash) && entry["profiles"].is_a?(Array)
      entry["profiles"]
    elsif entry.is_a?(Array)
      entry
    elsif scene["contrast_pair"].is_a?(Hash)
      [ scene.dig("contrast_pair", "case_a", "profile"), scene.dig("contrast_pair", "case_b", "profile") ].compact.uniq
    else
      []
    end
  end

  def ensure_v2_version!(exercise)
    ver = exercise.exercise_versions.find_or_initialize_by(version_number: 2)
    ver.assign_attributes(
      prompt_text: exercise.metadata["consigne"].presence || exercise.prompt_text,
      expected_answer: exercise.expected_answer,
      change_summary: "Situation CI V2 (Afrique de l’Ouest) · outil visuel SVG + 5 profils simulés",
      verdict: "documented",
      validator_label: "Validateur CI V2 + Node SVG",
      is_final: true
    )
    ver.save!
  end

  def upsert_contrast_pair_card!(notion, scene, slot)
    card = scene.fetch("initial")
    cp = scene.fetch("contrast_pair")
    cinfo = cp.fetch(slot == "A" ? "case_a" : "case_b")
    code = "CI-SYN-V2-#{scene.fetch('id')}-PAIR-#{slot}"
    scene_key = "#{scene.fetch('id')}_INIT"
    split = scene.fetch("split") == "validation" ? "val" : "test"
    paire_id = cp["paire_id"].presence || "#{scene.fetch('id')}-PAIR"
    prof_label = SimulatedProfileCatalog.label(cinfo["profile"])

    ex = Exercise.find_or_initialize_by(notion: notion, code: code)
    ex.assign_attributes(
      internal_ref: scene.fetch("source_item"),
      family: scene.fetch("family"),
      sub_notion: scene.fetch("family"),
      title: "Paire #{slot} (#{prof_label}) · #{scene.fetch('id')} · #{scene.fetch('skill')}",
      split: split,
      scene_key: scene_key,
      prompt_text: card.fetch("scene"),
      expected_answer: card.fetch("expected_answer").to_s,
      pedagogical_intent: "Cas #{slot} : #{cinfo['child_action']} → #{cinfo['expected_coach_focus']}",
      available_tools: Array(scene["coach_tools_available"]),
      validation_status: "validated",
      validation_passes_count: 1,
      current_version_number: 2,
      metadata: {
        "scene_id" => scene.fetch("id"),
        "phase" => "initial",
        "paire_id" => paire_id,
        "contrast_case" => cinfo.merge("slot" => slot),
        "planned_profiles" => [ cinfo["profile"] ].compact,
        "scene_title" => card.dig("tool_state", "title").presence || "#{scene.fetch('id')} · #{scene.fetch('skill')}",
        "consigne" => card.fetch("instruction"),
        "hint" => card.fetch("hint"),
        "invariant" => scene.fetch("invariant"),
        "tool_id" => scene.fetch("tool_id"),
        "tool_state" => card.fetch("tool_state"),
        "interaction_mode" => scene.fetch("interaction_mode"),
        "acceptable_answers" => Array(card["acceptable_answers"]),
        "typical_errors" => Array(card["typical_errors"]),
        "curriculum_source_codes" => [ scene.fetch("source_item") ],
        "source_file" => scene.fetch("source"),
        "evaluation_types" => %w[contrast_pair error_diagnosis],
        "primary_evaluation_type" => "contrast_pair",
        "version_tag" => "exp12_v2"
      }.compact
    )
    ex.save!
    ensure_v2_version!(ex)
    ex
  end

  def upsert_v2_card!(notion, scene, phase)
    card = scene.fetch(phase)
    suffix = phase == "initial" ? "INIT" : "TRANSFERT"
    code = "CI-SYN-V2-#{scene.fetch('id')}-#{suffix}"
    scene_key = "#{scene.fetch('id')}_#{suffix}"
    split = case scene.fetch("split")
            when "train" then "train"
            when "validation" then "val"
            when "test" then "test"
            else raise ArgumentError, "Split inconnu : #{scene['split']}"
            end

    eval_types = if split == "train"
      []
    elsif phase == "initial"
      %w[error_diagnosis new_situation]
    else
      %w[new_situation]
    end

    ex = Exercise.find_or_initialize_by(notion: notion, code: code)
    ex.assign_attributes(
      internal_ref: scene.fetch("source_item"),
      family: scene.fetch("family"),
      sub_notion: scene.fetch("family"),
      title: "#{phase == 'initial' ? 'Exercice' : 'Transfert autonome'} · #{scene.fetch('id')} · #{scene.fetch('skill')}",
      split: split,
      scene_key: scene_key,
      prompt_text: card.fetch("scene"),
      expected_answer: card.fetch("expected_answer").to_s,
      pedagogical_intent: scene.fetch("invariant"),
      available_tools: Array(scene["coach_tools_available"]),
      validation_status: "validated",
      validation_passes_count: 1,
      current_version_number: 2,
      metadata: {
        "scene_id" => scene.fetch("id"),
        "phase" => phase,
        "planned_profiles" => planned_profiles_for(scene),
        "scene_title" => card.dig("tool_state", "title").presence || "#{scene.fetch('id')} · #{scene.fetch('skill')}",
        "consigne" => card.fetch("instruction"),
        "hint" => card.fetch("hint"),
        "invariant" => scene.fetch("invariant"),
        "tool_id" => scene.fetch("tool_id"),
        "tool_state" => card.fetch("tool_state"),
        "interaction_mode" => scene.fetch("interaction_mode"),
        "acceptable_answers" => Array(card["acceptable_answers"]),
        "typical_errors" => Array(card["typical_errors"]),
        "curriculum_source_codes" => [ scene.fetch("source_item") ],
        "source_file" => scene.fetch("source"),
        "evaluation_types" => eval_types,
        "primary_evaluation_type" => eval_types.first,
        "version_tag" => "exp12_v2"
      }.compact
    )
    ex.save!
    ensure_v2_version!(ex)
    ex
  end
end
