module Admin
  module CatalogueHelper
    def catalogue_status(status)
      MekaV2::CatalogueReview::LABELS.fetch(status, "À vérifier")
    end

    def catalogue_coverage(cell)
      return "Arbre seul" unless cell[:lessons].positive?
      return "#{cell[:reviewed]}/#{cell[:exercises]} exercices relus" if cell[:reviewed].positive?
      return "Contenu importé · #{catalogue_status(cell[:courses].first)}" if cell[:courses].one?

      "Cours de statuts différents"
    end

    def catalogue_number(value)
      number_with_delimiter(value, delimiter: " ")
    end

    def catalogue_status_summary(counts)
      return "Aucun exercice" if counts.empty?
      return catalogue_status(counts.keys.first) if counts.one?

      MekaV2::CatalogueReview::LABELS.keys.filter_map do |status|
        count = counts.fetch(status, 0)
        next if count.zero?

        "#{catalogue_number(count)} #{catalogue_status(status).downcase}#{"s" if count > 1}"
      end.join(" · ")
    end

    def catalogue_proof_label(mode)
      { "reference" => "Réponse de référence", "blind" => "Relecture à l’aveugle",
        "arbitration" => "Arbitrage d’une réserve", "cross_check" => "Contre-vérification après correction" }.fetch(mode)
    end

    SUBJECT_ICONS = { "MATH" => :math, "READ" => :book, "CT" => :idea }.freeze
    DOMAIN_LABELS = {
      "calculation_and_operations" => "Calcul et opérations", "numbers_and_numeration" => "Nombres et numération",
      "quantities_and_measurement" => "Grandeurs et mesures", "space_geometry_and_data" => "Espace, géométrie et données",
      "problem_solving_and_proportionality" => "Problèmes et proportionnalité",
      "classification_and_criteria" => "Classement et critères", "evidence_and_judgment" => "Preuves et jugement",
      "inquiry_and_testing" => "Enquête et vérification", "observation_and_information" => "Observation et information",
      "patterns_and_logic" => "Régularités et logique", "alphabetic_code_and_word_reading" => "Code alphabétique et lecture de mots",
      "functional_and_documentary_reading" => "Lecture fonctionnelle et documentaire",
      "listening_and_reading_comprehension" => "Compréhension orale et écrite", "phonological_awareness" => "Conscience phonologique",
      "phrasing_and_fluency" => "Phrasé et fluidité", "vocabulary_and_syntax" => "Vocabulaire et syntaxe"
    }.freeze
    ICON_PATHS = {
      catalogue: "M3 4h4v16H3zM7 4h4v16H7zM13 5l4-1 4 15-4 1zM3 8h8M3 16h8",
      overview: "M3 3h7v7H3z M14 3h7v7h-7z M3 14h7v7H3z M14 14h7v7h-7z",
      gallery: "M3 5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z M3 17l5-5 4 4 4-5 5 6 M13 8a1.5 1.5 0 1 1-3 0 1.5 1.5 0 0 1 3 0",
      graph: "M15 5a3 3 0 1 1-6 0 3 3 0 1 1 6 0 M8 18a3 3 0 1 1-6 0 3 3 0 1 1 6 0 M22 18a3 3 0 1 1-6 0 3 3 0 1 1 6 0 M10.5 8l-4 7M13.5 8l4 7M8 18h8",
      tree: "M9 2h6v5H9zM2 16h6v5H2zM16 16h6v5h-6zM12 7v5M5 16v-4h14v4",
      book: "M12 6C9 4 5 4 2 5v14c3-1 7-1 10 1 3-2 7-2 10-1V5c-3-1-7-1-10 1v14",
      math: "M4 7h6M7 4v6M14 7h6M5 15l4 4M9 15l-4 4M14 15h6M14 19h6",
      idea: "M9 17v-1c0-2-4-3-4-7a7 7 0 0 1 14 0c0 4-4 5-4 7v1zM10 21h4M12 17v-6m-2-2 2 2 2-2",
      bank: "M4 6a8 3 0 1 0 16 0A8 3 0 1 0 4 6v12a8 3 0 0 0 16 0V6M4 12a8 3 0 0 0 16 0",
      journal: "M3 11a9 9 0 1 1 2 7M3 5v6h6M12 7v5l3 2",
      news: "M5 4h16v15a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8h3v10M10 8h7M10 12h7M10 16h4",
      users: "M15 8a4 4 0 1 1-8 0 4 4 0 1 1 8 0M3 21a8 6 0 0 1 16 0M18 5a4 4 0 0 1 0 7M19 15q3 2 3 5",
      mail: "M2 5h20v14H2zM3 6l9 7 9-7",
      lock: "M5 10h14v11H5z M8 10V7a4 4 0 0 1 8 0v3M12 14v3",
      sun: "M16 12a4 4 0 1 1-8 0 4 4 0 1 1 8 0 M12 2v2M12 20v2M2 12h2M20 12h2M5 5l1.5 1.5M17.5 17.5 19 19M5 19l1.5-1.5M17.5 6.5 19 5",
      moon: "M20.5 14a9 9 0 0 1-10-11 9.3 9.3 0 1 0 10 11Z",
      menu: "M3 5h18M3 12h18M3 19h18", close: "M5 5l14 14M19 5 5 19",
      arrow: "M5 12h14m-6-6 6 6-6 6", chevron: "M9 5l7 7-7 7",
      search: "M17 10a7 7 0 1 1-14 0 7 7 0 1 1 14 0 M15.5 15.5 21 21",
      edit: "M4 15 16 3l5 5L9 20l-6 1zM13 6l5 5",
      zoom_in: "M5 12h14M12 5v14", zoom_out: "M5 12h14",
      fit: "M3 9V3h6m6 0h6v6M3 15v6h6m6 0h6v-6",
      target: "M20 12a8 8 0 1 1-16 0 8 8 0 1 1 16 0M12 2v5M12 17v5M2 12h5M17 12h5",
      plane: "M3 4h18v16H3zM3 10h18M9 4v16",
      expand: "M9 3H3v6M15 3h6v6M9 21H3v-6M15 21h6v-6M3 3l6 6M21 3l-6 6M3 21l6-6M21 21l-6-6",
      cube: "M12 2 3 7v10l9 5 9-5V7L12 2ZM3 7l9 5 9-5M12 12v10",
      move: "M12 2v20M2 12h20M9 5l3-3 3 3M9 19l3 3 3-3M5 9l-3 3 3 3M19 9l3 3-3 3",
      orbit: "M21 8a10 5 0 1 1-4-2M17 2v5l-5-1M12 2v20",
      check: "M4 12l5 5L20 6", reset: "M3 5v6h6M3 11a9 9 0 1 1 2 7",
      sound: "M3 10v4M7 6v12M12 3v18M17 7v10M21 10v4"
    }.freeze

    def admin_icon(name, size = 18)
      tag.svg(viewBox: "0 0 24 24", width: size, height: size, fill: "none", stroke: "currentColor",
        "stroke-width": 1.8, "stroke-linejoin": "round", "stroke-linecap": "round", "aria-hidden": true,
        class: "admin-icon") { tag.path(d: ICON_PATHS.fetch(name)) }
    end

    def subject_label(code)
      MekaV2::Curriculum::SUBJECTS.fetch(code, code)
    end

    def subject_icon(code)
      tag.span(admin_icon(SUBJECT_ICONS.fetch(code), 19), class: "subject-symbol subject-#{code}")
    end

    def domain_label(unit)
      DOMAIN_LABELS.fetch(unit.domain, unit.domain)
    end

    def domain_options(domains)
      domains.map { |domain| [DOMAIN_LABELS.fetch(domain, domain), domain] }.sort_by(&:first)
    end

    def unit_badges(unit)
      badges = [tag.span(unit.optional? ? "☆ Facultatif" : "Socle", class: "badge #{unit.optional? ? 'badge-amber' : 'badge-muted'}")]
      if unit.channel_policy["screen_scope"] == "silent_preparation_only"
        badges << tag.span("Préparation orale", class: "badge badge-muted")
      end
      if unit.strict_hold?
        badges << tag.span("Hold strict", class: "badge badge-amber")
      end
      safe_join(badges, " ")
    end

    def classroom_path_for(**options)
      admin_class_path(@grade.code, @hub.filters.merge(options).compact)
    end

    def edit_variables_path(kind, record, filters = {})
      admin_record_path(kind, record, filters.merge(edit: 1, anchor: "edition"))
    end

    PASSAGE_LABELS = {
      "course" => "Présentation", "course_voice" => "Présentation", "course_detail" => "Explication",
      "lesson" => "Explication", "demonstration" => "Démonstration", "example_solution" => "Exemple résolu",
      "feedback" => "Retour", "hint" => "Indice", "review" => "Révision", "review_result" => "Correction",
      "try" => "Essai", "action" => "Action", "command" => "Consigne", "control" => "Vérification",
      "diagram_caption" => "Légende", "diagram_description" => "Description du schéma",
      "diagram_label" => "Étiquette", "diagram_situation" => "Situation illustrée", "diagram_title" => "Titre du schéma",
      "discovery" => "Découverte", "field_instruction" => "Consigne de réponse", "given_menu" => "Choix proposés",
      "glossary" => "Vocabulaire", "guide" => "Guidage", "instruction" => "Consigne", "joint_hint" => "Indice commun",
      "mini_answer" => "Réponse", "mini_description" => "Description", "mini_heading" => "Titre",
      "mini_option" => "Choix", "mini_task" => "Activité", "neutral" => "Lecture", "overview" => "Présentation",
      "problem" => "Problème", "representation_action" => "Manipulation", "representation_question" => "Question",
      "representation_text" => "Explication", "step_answer" => "Réponse à l’étape", "step_focus" => "Objectif de l’étape",
      "step_prompt" => "Consigne de l’étape", "tool" => "Outil", "walkthrough" => "Explication guidée",
      "worked_answer" => "Réponse expliquée", "worked_step" => "Étape de résolution", "answer" => "Réponse",
      "drawing" => "Dessin", "example" => "Exemple", "example_result" => "Résultat de l’exemple",
      "example_step" => "Étape de l’exemple", "justification" => "Justification", "key" => "Repère",
      "label" => "Libellé", "meaning" => "Sens", "navigation" => "Navigation", "notebook" => "Cahier",
      "option" => "Choix", "step_result" => "Résultat de l’étape", "term" => "Terme", "variant_choice" => "Autre choix",
      "variant_demonstration" => "Autre démonstration", "variant_prompt" => "Autre consigne", "visual" => "Illustration",
      "visual_action" => "Action illustrée", "cell" => "Case", "column" => "Colonne", "row_description" => "Lecture de la ligne",
      "situation" => "Situation", "solution_step" => "Étape de résolution", "statement" => "Énoncé",
      "table_title" => "Titre du tableau", "variant_scene" => "Autre situation", "variant_statement" => "Autre énoncé"
    }.freeze

    def passage_label(spec)
      keys = spec["kind"].presence || spec["roles"].presence || spec["phase"]
      Array(keys).filter_map { |key| PASSAGE_LABELS[key] }.uniq.join(" · ").presence ||
        (spec["stimulus_id"] ? "Stimulus sonore" : "Lecture")
    end

    CATEGORY_LABELS = {
      "ct_contexts" => "Situations de réflexion", "unit_preset" => "Unités de mesure",
      "lexical_pool" => "Répertoire de mots", "visual_atlas" => "Atlas visuel",
      "phonology_bank" => "Phonologie", "story_material" => "Récits",
      "board" => "Support", "person" => "Prénom", "school" => "Fournitures scolaires", "event" => "Événement",
      "token" => "Objet à manipuler", "figure" => "Figurine", "box" => "Contenant", "practice" => "Mot d’exercice",
      "craft" => "Motif", "paint" => "Matériel de peinture", "snack" => "Goûter"
    }.freeze

    def lexical_details(word)
      gender = { "m" => "Masculin", "f" => "Féminin", "n" => "Neutre" }[word.gender]
      onset = { "c" => "consonne initiale", "v" => "voyelle initiale" }[word.onset]
      [word.plural.presence, gender, onset].compact.join(" · ")
    end

    def speech_type(spec)
      kind = spec["kind"] || spec["roles"]&.join(", ") || "Stimulus sonore"
      [spec["phase"], kind, spec["field_id"]].compact.join(" · ")
    end

    def speech_text(spec)
      return spec["text"] if spec["text"].present?
      return spec["transcript"] if spec["kind"] == "spoken_source" && spec["transcript"].present?
      stimulus = spec["stimulus_spec"] || {}
      return stimulus["studio_text"] if stimulus["studio_text"].present?
      if stimulus["ipa"].present?
        return ["Transcription phonétique", stimulus["ipa"], stimulus["articulation_fr"]].compact.join(" · ")
      end
      "Référence sonore seule"
    end

    def remediation(error)
      error.strategy&.dig("tool", "use") || error.strategy&.dig("hints", 0) || "Source à isoler et à vérifier."
    end
  end
end
