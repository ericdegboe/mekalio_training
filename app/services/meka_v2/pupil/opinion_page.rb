# frozen_string_literal: true

module MekaV2
  module Pupil
    # CT-REP-02a. The two messages and their author form one answer.
    # The child, the workshop and the replay use the same public wording.
    class OpinionPage < NotebookPage
      # CT-REP-02a · document.speech ↔ table.data. Illustration and portraits
      # decorate the public material and never determine eligibility.
      TEMPLATE = "opinion"
      VIEWS = { base: "Revenir aux paroles des deux enfants", speakers: "Aligner les messages avec le nom de chaque enfant" }.freeze
      ARTWORK = { "danse" => "dance.png", "partie" => "football.png", "repas" => "rice.png",
        "mur" => "pencil.png", "conte" => "book.png", "jardin" => "garden.png" }.freeze
      UNIT_ARTWORK = { "CT-CE1-A02" => ARTWORK.fetch("danse") }.freeze
      PORTRAITS = { "Afi" => "portrait-03", "Moussa" => "portrait-01",
        "Amadou" => "portrait-07", "Aminata" => "portrait-02",
        "Aïcha" => "portrait-04", "Adama" => "portrait-06",
        "Koffi" => "portrait-08", "Fatou" => "portrait-05" }.freeze
      QUESTIONS = {
        "event" => "Quel message raconte ce qui s’est passé ?",
        "judgement" => "Quel message donne un avis ?",
        "owner" => "Qui donne cet avis ?"
      }.freeze

      def self.compatible?(task)
        table = task.support
        return false unless table&.dig("type") == "tableau" && table["title"].present? && table["columns"]&.size == 3
        rows = table["rows"]
        return false unless rows.is_a?(Array) && rows.size == 2 &&
          rows.all? { |row| row.is_a?(Array) && row.size == 3 && row.all? { |value| value.is_a?(String) && value.present? } }
        return false unless task.fields.pluck("id") == QUESTIONS.keys

        task.fields.all? do |field|
          values = rows.pluck(field["id"] == "owner" ? 1 : 0)
          field["type"] == "choix" && values.uniq.size == 2 && field["options"].is_a?(Array) &&
            field["options"].size == 2 && (values - field["options"]).empty?
        end
      end

      def title = @task.support.fetch("title")
      def illustration = ARTWORK.values_at(*title.downcase.scan(/\p{L}+/)).compact.first
      def portrait(name)
        id = PORTRAITS[name]
        SatinLibrary.open.asset(id)&.fetch("id") if id
      end

      def opinion_title(name)
        "L’avis #{of_name(name)}"
      end

      def fields
        @fields ||= @task.fields.map { |field| field.merge("label" => QUESTIONS.fetch(field.fetch("id"))) }
      end

      def screen_description(support)
        text = support.view == :speakers ? "Tableau des messages, des prénoms et des paroles." :
          "Deux enfants prennent la parole, chacun dans une bulle."
        names = support.pointed
        names.empty? ? text : "#{text} Repère sur #{names.join(" et ")}."
      end

      def controls(support)
        actions = support.point_controls
        if support.view == :speakers
          actions << [:base, "Voir les bulles"]
        elsif support.study.errors_count.positive?
          actions << [:speakers, "Voir le tableau"]
        end
        actions
      end

      def instruction(view, marked)
        return view == :speakers ? "Retouche la ligne pour effacer." : "Retouche la bulle pour effacer." if marked

        view == :speakers ? "Pour souligner, touche une ligne." : "Pour souligner, touche une bulle."
      end

      def hint(answer, view, marked)
        if answer["event"] && answer["event"] == answer["judgement"]
          view == :speakers ? "Tu as choisi deux fois la même ligne. Laquelle raconte ce qui s’est passé ?" :
            "Tu as choisi deux fois le même message. Lequel raconte ce qui s’est passé ?"
        elsif view == :speakers
          "Suis chaque ligne du prénom aux paroles. Qui dit ce qu’il pense ?"
        elsif marked
          "La phrase soulignée raconte-t-elle ce qui s’est passé ou ce que quelqu’un pense ?"
        else
          "Relis les deux messages. Dans lequel un enfant dit-il ce qu’il pense ?"
        end
      end
    end
  end
end
