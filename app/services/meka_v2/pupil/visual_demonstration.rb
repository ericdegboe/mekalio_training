# frozen_string_literal: true

module MekaV2
  module Pupil
    # All three frames and their narration use the material of this exercise.
    # Do not read a worked example from the lesson.
    class VisualDemonstration
      def initialize(support)
        @support = support
      end

      def steps
        raise StudyFlow::Stale unless @support.study.phase == "demonstration"

        case @support.kind
        when :places
          tens, ones = @support.numbers
          total = tens * 10 + ones
          check!("agrees" => "Non", "number" => total)
          ["À gauche, je vois #{tens} dizaine, soit #{tens * 10} bâtonnets.",
            "À droite, j’ajoute les #{ones} bâtonnets seuls.",
            "Je lis #{total} et je réponds non à Rokia, car le paquet vaut dix."]
        when :letters
          left, right = @support.letters
          check!("join" => (left + right).downcase)
          ["Je commence par la lettre #{left}, à gauche.",
            "Je suis la flèche vers la lettre #{right}.",
            "Je réunis les deux lettres et je lis « #{answers.fetch("join")} »."]
        when :bundles
          a, b = @support.numbers
          packs = a / 10 + b / 10
          loose = a % 10 + b % 10
          check!("total" => a + b)
          raise AdaptiveSupport::Unavailable unless loose.between?(10, 19)
          ["En réunissant les #{a} et les #{b} bâtonnets, je vois #{packs} paquets de dix et #{loose} bâtonnets seuls.",
            "Avec dix de ces bâtonnets, je forme un nouveau paquet et il en reste #{loose - 10} seuls.",
            "Je compte #{packs + 1} paquets de dix et #{loose - 10} bâtonnets seuls, soit #{a + b} bâtonnets en tout."]
        when :directions
          first, second = @support.ordered_directions
          raise AdaptiveSupport::Unavailable unless [first, second].sort == answers.fetch("pick").sort
          ["Dans la première ligne, « après » me dit de #{first.sub(" → ", ", puis d’")}.",
            "Dans la deuxième ligne, je dois d’abord #{second.sub(" → ", ", puis ")}.",
            "Je choisis une suite pour chaque ligne en suivant l’ordre des gestes."]
        when :calendar
          _, month, start, _, finish = @support.numbers
          check!("premier" => start + 1, "jours" => finish - start)
          ["Le #{start} #{month} est le jour du départ, je ne le compte pas.",
            "Je commence le lendemain, le #{start + 1} #{month}.",
            "Du #{start + 1} au #{finish} #{month} inclus, je compte #{finish - start} jours."]
        when :opinion
          report, opinion = @support.rows
          check!("event" => report.first, "judgement" => opinion.first, "owner" => opinion.second)
          ["Dans le premier message, #{report.second} raconte le salut des danseurs, un événement qu’on peut vérifier.",
            "Dans le second message, « superbe » dit ce que la personne pense de la danse.",
            "Je remonte au prénom du second message et je vois que c’est #{opinion.second} qui donne son avis."]
        when :ribbons
          length, a, b = @support.numbers
          raise AdaptiveSupport::Unavailable unless a < b && (length % a).zero? && (length % b).zero?
          check!("ruban" => "A")
          ["Je partage les #{length} centimètres du ruban A en #{a} parts égales de #{length / a} centimètres.",
            "Pour B, les mêmes #{length} centimètres donnent #{b} parts de #{length / b} centimètres.",
            "En alignant les deux parts, je vois que celle du ruban A est la plus longue."]
        when :timetable
          row, col = @support.workshop_target
          data = @support.rows.fetch(row)
          day = @support.task.support.fetch("columns").fetch(col)
          check!("response" => data.fetch(col))
          ["Je suis la ligne de l’atelier de #{data.first}.",
            "Je descends la colonne du #{day} jusqu’à cette ligne.",
            "À leur croisement, je lis le prénom #{data.fetch(col)}."]
        when :triangle
          ab, ac, bc = @support.numbers
          raise AdaptiveSupport::Unavailable unless [ab, ac, bc].uniq.size == 3
          check!("isocele" => "Non")
          raise AdaptiveSupport::Unavailable unless (ac - bc).abs < ab && ab < ac + bc
          ["Sur la base AB de #{ab} centimètres, je pique en A et je trace un arc de rayon #{ac} centimètres.",
            "Depuis B, je trace un arc de rayon #{bc} centimètres et je place C au croisement des arcs, au-dessus de la base.",
            "Je relie C à A et à B, puis je constate que le triangle n’est pas isocèle car ses trois côtés ont des longueurs différentes."]
        when :reasoning
          fact, _rule, first, = @support.rows.map(&:last)
          step, reason = answers.values_at("broken_step", "problem")
          raise AdaptiveSupport::Unavailable unless step == @support.rows[2][0] && reason.present? &&
            fact.split.last != first.split.last && answers.all? { |field, value| @support.task.fields.find { |f| f["id"] == field }&.fetch("options")&.include?(value) }
          ["Le fait dit « #{fact} ».",
            "À la première étape, je lis « #{first} » et je compare les deux couleurs.",
            "Je m’arrête à l’étape 1, car #{reason.sub(/\A./, &:downcase)}."]
        when :portraits
          girls = @support.portraits.select { |sentence| sentence.include?("une fille") }
          candidates = girls.select { |sentence| sentence.include?("un timbre") }
          raise AdaptiveSupport::Unavailable unless candidates.one?
          name = candidates.first.split(",").first
          check!("response" => name)
          ["Le pronom « elle » me fait garder les deux filles, #{girls.map { |s| s.split(",").first }.join(" et ")}.",
            "Je vérifie dans leurs deux phrases laquelle tient un timbre.",
            "Seule #{name} réunit les deux indices, c’est donc elle que la note désigne."]
        when :headline
          place, _, group, day, _, count = @support.rows.map(&:last)
          quantity = "Environ #{count.downcase} passages"
          check!("quantity_kind" => quantity, "reference_group" => group, "reference_day" => day)
          ["Le nombre de passages est arrondi, donc je garde « #{quantity.downcase} ».",
            "Je limite le titre au groupe « #{group} » et au seul jour observé, le #{day.downcase}.",
            "J’écris « #{day}, #{group.sub(/\A./, &:downcase)} ont fait #{quantity.downcase} à #{place.downcase} »."]
        end
      end

      private

      def answers
        @answers ||= @support.task.exercise.payload.dig("correction", "controls").to_h do |c|
          [c.fetch("field"), c.fetch("reference")]
        end
      end

      def check!(expected)
        raise AdaptiveSupport::Unavailable, "La figure et la correction ne concordent pas." unless answers == expected
      end
    end
  end
end
