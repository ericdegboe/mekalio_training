# frozen_string_literal: true

module Meka
  class PrimaryAdapter
    MODALITIES = %w[saisie_clavier clic_choix ordre_cartes clic_zone_texte manipulation_widget].freeze
    APPROACH_KEYS = {
      "classique"=>"standard", "visuelle_singapour"=>"singapore_visual", "rampe_kumon"=>"kumon_progression",
      "concrete_cahier"=>"workbook", "nom"=>"name", "modalite_recommandee"=>"recommended_modality",
      "famille_support"=>"support_family", "geste_ecran"=>"screen_action", "etapes"=>"steps",
      "paliers"=>"levels", "palier"=>"level", "objectif"=>"objective", "micro_exercice"=>"short_exercise",
      "attendu"=>"expected", "option_cahier_disponible"=>"workbook_available",
      "description"=>"description", "invariant"=>"invariant", "usage"=>"usage"
    }.freeze
    attr_reader :exercise

    # Use the very same version of the card for the controls and the verdict.
    def initialize(node, card)
      role = self.class.role!(node, card)
      @interaction = Interaction.new(card)
      @exercise = Exercise.new(
        code: card.fetch("code"), unit: node.fetch("id"), grade: node.fetch("classe"),
        subject: node.fetch("matiere"), role: role,
        source: { kind: "catalogue", reference: "#{node.fetch("dossier")}/unite.json",
                  digest: node.fetch("empreintes").fetch("unite.json"), tool: card.fetch("outil"),
                  family: card.fetch("type"), notebook: card.fetch("option_cahier_disponible") },
        skill: node.fetch("title"), prerequisites: node.fetch("prerequis"),
        modality: card.fetch("modalite_app"), steps: stages(card), interaction: Exercise.single(@interaction.public_spec),
        correction: { answer: card.fetch("reponse"), explanation: card.fetch("justification"),
                      criteria: card.fetch("critere"), steps: card.fetch("etapes_verifiees"),
                      order: card["ordre"], anchor: card["ancre"] }.compact,
        pedagogy: { method: node.fetch("methode"), invariant: node.fetch("invariant"),
                    error: card.fetch("erreur"), hints: card.fetch("relances_progressives"),
                    approaches: translate_approaches(card.fetch("approches")), forbidden: card.fetch("interdit_de_dire") }
      )
    end

    def grade(answer)
      status = Grading.grade(exercise,answer).fetch(:status)
      { "juste"=>"correct", "incorrect"=>"incorrect", "revue"=>"review" }.fetch(status) { raise ArgumentError }
    end

    def self.role!(node, card)
      code = card.fetch("code")
      prefix = [node.fetch("classe"), node.fetch("matiere"), node.fetch("id").last(2)].join("-")
      role = code[/\A#{Regexp.escape(prefix)}-(PRAC|IND|RET|ASMT-[AB])-\d+\z/, 1]
      raise ArgumentError, "Rattachement ou rôle incohérent" unless role &&
        card.fetch("usage", role) == role && card.fetch("unite", node["id"]) == node["id"] &&
        !(role == "PRAC" && card["reserve"]) && MODALITIES.include?(card.fetch("modalite_app"))
      role
    end

    private

    def translate_approaches(value)
      case value
      when Hash
        value.to_h { |key, child| [APPROACH_KEYS.fetch(key), translate_approaches(child)] }
      when Array then value.map { |child| translate_approaches(child) }
      else value
      end
    end

    def stages(card)
      if card.key?("etapes")
        parts = card.fetch("etapes")
        raise ArgumentError unless parts.is_a?(Array) && parts.length >= 2 && !card["masquer_apres_lecture"]
        return parts.map { |part| { scene: part.fetch("scene"), prompt: part.fetch("consigne"), mask: false } }
      end

      scene = card.fetch("scene_visible") { card.fetch("scene") }
      prompt = card.fetch("consigne")
      audio = card["audio_meka"].presence
      if card["masquer_apres_lecture"]
        raise ArgumentError if audio || scene.blank?
        oral = card["oral"]
        first, recall = if oral.is_a?(Array) && oral.size >= 3
          [oral.take(2).join(" "), oral.drop(2).join(" ")]
        else
          ["Lis le texte, puis masque-le.", prompt]
        end
        return [{ scene: scene, prompt: first, mask: true }, { scene: "", prompt: recall, mask: true }]
      end
      [{ scene: stimulus(scene), prompt: prompt, audio: audio, mask: false }]
    end

    # Some passages end with a second copy of all their controls. Remove
    # only the entire repeated list, preserving the rest of the prompt and
    # keeping the original order of shuffled choices out of the pupil view.
    def stimulus(scene)
      control = @interaction.public_spec
      return scene unless %w[choice order].include?(control[:kind])
      labels = control.fetch(:options).map(&:squish)
      lists = [labels.join(" · "), "Cartes · #{labels.join(" · ")}", "Cartes · #{labels.join(" • ")}"]
      lists << "Deux bandes à comparer · « #{labels.join(" » et « ")} »." if labels.size == 2
      passage, _, last = scene.rpartition("\n")
      lists.include?(last.squish) ? passage.rstrip : scene
    end
  end
end
