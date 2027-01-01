# frozen_string_literal: true

module MekaV2
  module Pupil
    class BundlePage < NotebookPage
      # M-REP-02b · direct.data + paper.grid, then tokens.bundles.
      TEMPLATE = "carry_sum"
      VIEWS = { base: "Revenir au calcul sur la feuille quadrillée",
        split: "Manipuler les paquets de dix et les bâtonnets seuls",
        decompose: "Séparer dizaines et unités" }.freeze
      UNIT_ARTWORK = { "M-CP2-C02" => "stick-bundle.svg" }.freeze
      STICK_STEPS = ["Je réunis les bâtonnets seuls", "J’attache 10 bâtonnets"].freeze
      INSTRUCTIONS = ["Touche les bâtonnets seuls pour les réunir.",
        "Touche les dix bâtonnets pour les attacher."].freeze

      def self.compatible?(task)
        return false unless task.fields.one? && task.fields.first.values_at("id", "type") == %w[total entier]
        table = task.support
        return false unless table&.dig("type") == "tableau" && table["rows"].is_a?(Array) && table["rows"].one?
        row = table["rows"].first
        return false unless row.is_a?(Array) && row.size == 2 && row.all?(Integer)

        a, b = row
        a.between?(1, 99) && b.between?(1, 99) && a % 10 + b % 10 >= 10 &&
          task.steps.first&.fetch("scene", nil).present? && task.steps.first["prompt"].present?
      end

      def title
        name = scene.split.first
        "Les #{answer_unit} #{of_name(name)}"
      end

      def illustration = "stick-bundle.svg"
      def heading = "Trouve le total."
      def answer_unit = super.presence || "bâtonnets"
      def scene = @task.steps.first.fetch("scene")
      def question = @task.steps.first.fetch("prompt").sub(/ +\?\z/, " ?")
      def missing_message = "Écris ta réponse avant de vérifier."
      def duplicate_message = "Tu as déjà essayé ce nombre. Tu peux montrer ton calcul ou changer ta réponse."
      def instruction(stage) = INSTRUCTIONS[stage]

      def screen_description(support)
        case support.view
        when :decompose then "Les deux dernières colonnes de la feuille indiquent les dizaines et les unités."
        when :split then "Les paquets de dix sont séparés des bâtonnets seuls. " + bundle_state(support.moves.size)
        else "Feuille quadrillée de quatre lignes avec un pavé de calcul."
        end
      end

      def bundle_state(count)
        ["Les deux quantités de départ sont visibles.", "Les bâtonnets seuls sont réunis.",
          "Un nouveau paquet de dix est formé."].fetch(count)
      end

      def draft_class = CalculationDraft

      def alternatives(view, study)
        available = VIEWS.except(view)
        available = available.except(:decompose) unless study.persisted? && study.errors_count.positive?
        available
      end

      # The two paper layouts share one draft. Keep the original gesture
      # indices in the signed workshop and compute switch positions last.
      def controls(support)
        view = support.view

        tools = if view == :split
          stick_actions(support.moves.size).values.map.with_index { |label, i| [i, label] } << [:base, "Calcul"]
        else
          [[:split, "Bâtonnets"], [:write, CalculationDraft::LABEL]]
        end
        tools << [:base, "Feuille simple"] if view == :decompose
        tools << [:decompose, VIEWS[:decompose]] if alternatives(view, support.study).key?(:decompose)
        tools
      end

      # Both grouping gestures occupy position zero in the existing replay log.
      # History buttons only change the prefix, never the graded answer.
      def stick_observations(moves)
        raise AdaptiveSupport::Unavailable unless moves.size <= STICK_STEPS.size && moves.all?("p2:0")

        STICK_STEPS.take(moves.size)
      end

      def stick_actions(stage)
        actions = {}
        actions[:group] = STICK_STEPS[stage] if stage < STICK_STEPS.size
        actions.merge!(undo: "Annuler", restart: "Recommencer") if stage.positive?
        actions
      end

      def move_sticks(moves, position)
        case stick_actions(moves.size).keys.fetch(position)
        when :group then moves + ["p2:0"]
        when :undo then moves[0...-1]
        when :restart then []
        end
      end

      def same_answer?(previous, answer)
        value = answer["total"].to_s
        value.match?(/\A[+-]?\d+\z/) && value.to_i == previous["total"].to_i
      end

      def hint(support, answer)
        if support.view == :split
          return ["Quels bâtonnets peux-tu réunir pour faire une dizaine ?",
            "Combien de bâtonnets faut-il pour faire un paquet ?",
            "Regarde le nouveau paquet. L’as-tu compté avec les autres ?"].fetch(support.observations.size)
        end

        return "Tu peux écrire ton calcul au brouillon pour me montrer comment tu as cherché." if support.draft.empty?

        support.draft.hint(support.numbers, answer.fetch("total").to_i, hints: {
          wrong_operator: "On apporte encore des #{answer_unit}. Leur nombre augmente ou diminue ?",
          missing_ten: "As-tu compté le nouveau paquet de dix avec les autres ?"
        })
      end
    end
  end
end
