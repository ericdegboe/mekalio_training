module SimulatedProfileCatalog
  PROFILES = {
    "regle_fausse" => {
      code: "regle_fausse",
      name: "Idée fausse tenace",
      tone: "amber",
      merges: "Misconception + Trop confiant",
      observable: "Applique une règle fausse précise et peut répéter son choix après une simple remarque orale.",
      coach_goal: "Sortir le bon outil visuel de preuve sans répéter la même phrase ni donner la réponse."
    },
    "progres_gradue" => {
      code: "progres_gradue",
      name: "Progrès partiel / étayage gradué",
      tone: "iris",
      merges: "En difficulté + Progrès partiel",
      observable: "Se trompe d’abord, corrige une partie au 2e essai ou résiste jusqu’à la démonstration.",
      coach_goal: "Reconnaître d’abord ce qui est devenu juste, changer d’angle au 2e indice, puis montrer (« Je te montre… ») si besoin."
    },
    "blocage_geste_pause" => {
      code: "blocage_geste_pause",
      name: "Blocage tactile ou hésitation",
      tone: "blue",
      merges: "Blocage moteur (M01) + Découragé (pause)",
      observable: "Appui sans dépôt (aucun_depot_effectue) sur un glisser, ou pause sans validation.",
      coach_goal: "Activer passer_en_mode_toucher sur blocage moteur, ou débloquer une pause par un tout petit premier geste."
    },
    "consigne_incomprise" => {
      code: "consigne_incomprise",
      name: "Français ou focus visuel",
      tone: "rose",
      merges: "Difficulté linguistique + Distrait",
      observable: "Clique un détail voyant ou répond à un autre critère par incompréhension d’un mot français.",
      coach_goal: "Reformuler en français très simple avec un repère visuel direct, sans jamais accuser l’enfant."
    },
    "rapide_ou_hasard" => {
      code: "rapide_ou_hasard",
      name: "Réussite rapide ou vérifiée au transfert",
      tone: "green",
      merges: "Élève rapide + Élève qui devine",
      observable: "Réussit vite (ou du 1er coup), puis confirme ou échoue sur la carte Transfert autonome.",
      coach_goal: "Valider sobrement sans sur-expliquer ni inventer d’intention, et ancrer la règle en 1 phrase."
    }
  }.freeze

  def self.all
    PROFILES.values
  end

  def self.fetch(code)
    PROFILES[code.to_s]
  end

  def self.label(code)
    PROFILES.dig(code.to_s, :name) || code.to_s
  end
end
