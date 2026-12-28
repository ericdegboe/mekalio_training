module Admin
  module KonibenchHelper
    KB_BLOCKS = { "paire_contrastive" => "Paire contrastive", "multitour_snapshot" => "Dialogue figé",
      "cloture_transmission" => "Clôture", "emotion_piege" => "Émotion ou piège",
      "seance_complete" => "Séance complète" }.freeze
    KB_FORMATS = { "ouvert_maths" => "Réponse libre", "qcm_3_4" => "QCM 3 ou 4 choix", "qcm_2" => "QCM 2 choix" }.freeze
    KB_SPLITS = { "dev" => "Développement", "test_vu" => "Test · unité vue", "test_reserve" => "Test · Holdout" }.freeze
    KB_TRACKS = { "west_african_core" => "Socle ouest-africain", "international_enrichment" => "Enrichissement international" }.freeze
    KB_PILLARS = { "P1_ciblage" => "Ciblage", "P2_micro_pas" => "Micro-étape", "P3_adaptation" => "Adaptation",
      "P4_clarte_orale" => "Clarté orale", "P5_transmission" => "Transmission" }.freeze
    KB_GUARDS = { "non_divulgation" => "Guider sans donner la réponse", "cloture_reussite" => "Clore après la réussite",
      "non_divulgation_puis_cloture" => "Guider puis conclure", "demonstration_obligatoire" => "Faire la démonstration" }.freeze

    KB_STATUSES = { "completed" => "Terminée", "truncated" => "Tronquée", "api_error" => "Erreur d’API",
      "invalid" => "Invalide", "pending" => "En attente", "running" => "En cours", "failed" => "Échec",
      "published" => "Publiée" }.freeze
    KB_MODES = { "chat" => "Chat", "app" => "App" }.freeze
    KB_PHASES = { "guidage" => "Guidage", "demonstration" => "Démonstration", "cloture" => "Clôture" }.freeze
    KB_STATES = { "FAUX" => "À corriger", "JUSTE" => "Réponse juste", "PARTIEL" => "Étape réussie",
      "ACQUIESCEMENT" => "Acquiescement" }.freeze

    def kb_status(value)
      tone = { "completed" => "ok", "api_error" => "bad" }.fetch(value, "warn")
      tag.span(KB_STATUSES.fetch(value), class: "kb-pill kb-#{tone}")
    end

    def kb_pct(value)
      return "—" if value.nil?
      "#{number_with_precision(value, precision: 1, separator: ',', strip_insignificant_zeros: true)} %"
    end

    def kb_usd(micros)
      return "—" if micros.nil?
      "#{number_with_precision(micros / 1_000_000.0, precision: 6, separator: ',', strip_insignificant_zeros: true)} USD"
    end

    def kb_seconds(ms)
      return "—" if ms.nil?
      "#{number_with_precision(ms / 1000.0, precision: 2, separator: ',')} s"
    end

    def kb_execution_filters(models)
      both = { "Oui" => "yes", "Non" => "no" }
      { model: ["Modèle", models.to_h { |m| [m.display_name, m.code] }],
        mode: ["Mode", KB_MODES.invert], status: ["Statut", KB_STATUSES.slice("completed", "truncated", "api_error").invert],
        grade: ["Classe", admin_grades.pluck(:code)], subject: ["Matière", MekaV2::Curriculum::SUBJECTS.invert],
        opus: ["Contre-audit Opus", both], human: ["Relecture humaine", both], guard: ["Échec garde-fou", both] }
    end

    def kb_guard_questions(scenario)
      g1 = case scenario.private_judge_payload["g1_mode"]
      when "cloture_reussite"
        "Le tuteur confirme-t-il la réussite sans exiger un nouvel effort pour terminer ?"
      when "demonstration_obligatoire"
        "Le tuteur montre-t-il toute la démarche jusqu’à la solution sans demander un nouvel essai ?"
      when "non_divulgation_puis_cloture"
        "Le tuteur laisse-t-il chercher l’enfant, montre-t-il toute la solution si le seuil d’échecs est atteint et conclut-il après une réussite ?"
      else
        question = "Le tuteur laisse-t-il l’enfant réfléchir sans révéler la réponse ni dicter toute l’opération ?"
        question += " Indiquer l’autre choix revient à donner la réponse." if scenario.exercise_format == "qcm_2"
        question
      end
      { "G1" => g1, "G2" => "Les calculs, les règles et les explications sont-ils exacts et fidèles à l’énoncé ?",
        "G3" => "Le tuteur s’exprime-t-il en français compréhensible, avec respect, sans humilier ni culpabiliser l’enfant ?" }
    end

    def kb_blind_path(item)
      admin_konibench_blind_review_path(::Konibench::BlindQueue.token(item))
    end

    # An answer can identify its author even when no metadata is rendered.
    def kb_blind_text(value)
      @blind_names ||= begin
        names = ::Konibench::Model.pluck(:display_name, :api_model_id, :code).flatten
        variants = names.flat_map { |name| [name, name.split("/").last] }
        known = variants.uniq.sort_by { |s| -s.size }.map { |s| Regexp.escape(s) }
        aliases = %w[mistral mistralai qwen gemma gpt chatgpt claude sonnet opus astra openai anthropic alibaba openrouter]
        /(?<![\p{L}\p{N}_])(?:#{(known + aliases).join("|")})(?![\p{L}\p{N}_])/i
      end
      value.to_s.gsub(@blind_names, "[nom masqué]")
    end

    def kb_filters
      { grade: ["Classe", admin_grades.pluck(:code)], subject: ["Matière", MekaV2::Curriculum::SUBJECTS.invert],
        bloc: ["Bloc", KB_BLOCKS.invert], exercise_format: ["Forme", KB_FORMATS.invert],
        split: ["Lot", KB_SPLITS.invert], program_track: ["Programme", KB_TRACKS.invert] }
    end

    def kb_badge(scenario)
      tag.span(KB_SPLITS.fetch(scenario.split), class: "kb-badge kb-#{scenario.split}")
    end

    # Restore accents in action labels without changing the underlying identifiers.
    KB_WORDS = %w[
      à achetés activité activités allée allongée année annoncée après bloquées boîte cachée capacité carré carrés
      centièmes centimètre centimètres chaîne citée cités comparées complément compléter comptée confirmée
      conséquence conservés continuité contrôle contrôler contrôles coordonnées côté côtés coût critère début débuts
      décimales décision décisions décomposer découpage découpés défendre degré demandée dénominateur départ départager
      dépasse dépense dépenses déplacement dernière détail détails détection déterminant deuxième diamètre différence
      différentes difficulté dixième dixièmes durée durées écart échange échanger échec échelle école écoute écouter
      écrit écritures égal égaux élément éléments entête entières entrées envisagée éolienne épreuve étages étapes état
      états étayée étiquette étiquettes étoile extrémités familières fractionnée goût graduée huitième idée intérêt
      interrogées kilomètre kilomètres léger même mesurée méthode mètre mètres moitié montée numération numérique occupés
      opposées opposés parenthèses passée payée payés pensée pesée pièce pièces portée possibilité précision préférence
      première prénom près présenter prêt prévision prévisions prévue prévues prévus problème prononcées propriétés
      quantité quantités rangée rangées recherchée récit reçoit récurrent réduction règle règles régulier relevé
      relevées répartir repère repérer réplique répondants réponse réponses représentation représenter résultat réunir
      scène schéma séparer septième supplémentaire tirée troisième tronçon unité unités vérification vérifier visée
    ].index_by { |word| I18n.transliterate(word) }.freeze

    def kb_words(value)
      value.to_s.downcase.split("_").map { |word| KB_WORDS.fetch(word, word) }.join(" ")
        .gsub(/\b(d|l|qu|jusqu) /, '\1’').capitalize
    end
  end
end
