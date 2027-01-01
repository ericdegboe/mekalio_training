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
        build_steps
      end

      private

      def build_steps
        return @support.worked_example.steps if @support.interactive_page?

        case @support.kind
        when :decoding then decoding_steps(@support.notebook_page)
        when :graphemes then grapheme_steps(@support.notebook_page)
        when :bundles then bundle_steps
        when :opinion then opinion_steps
        else raise AdaptiveSupport::Unavailable
        end
      end

      def bundle_steps
        a, b = @support.numbers
        unit = @support.notebook_page.answer_unit
        packs = a / 10 + b / 10
        loose = a % 10 + b % 10
        check!("total" => a + b)
        raise AdaptiveSupport::Unavailable unless loose.between?(10, 19)
        rest = loose == 11 ? "un bâtonnet seul" : "#{loose - 10} bâtonnets seuls"
        opening = unit == "bâtonnets" ? "En réunissant les #{a} et les #{b} bâtonnets, je vois" :
          "Je représente les #{a} et les #{b} #{unit} avec des bâtonnets. Je vois"
        ["#{opening} #{packs} paquets de dix et #{loose} bâtonnets seuls.",
          loose == 10 ? "Je forme un nouveau paquet de dix. Il ne reste aucun bâtonnet seul." :
            "Je forme un nouveau paquet de dix et il reste #{rest}.",
          "Je compte #{packs + 1} paquets de dix#{" et #{rest}" if loose > 10}, soit #{a + b} #{unit} en tout."]
      end

      def opinion_steps
        report, opinion = @support.opinion_messages
        check!("event" => report.first, "judgement" => opinion.first, "owner" => opinion.second)
        ["Dans le #{report.first.downcase}, #{report.second} raconte ce qui s’est passé.",
          "Dans le #{opinion.first.downcase}, les mots « #{@support.opinion_cue} » indiquent un avis.",
          "Je regarde le prénom à côté du #{opinion.first.downcase} et je vois que c’est #{opinion.second} qui donne son avis."]
      end

      def grapheme_steps(page)
        check!(page.solution)
        group = page.group
        choice = answers.values.first
        case page.layout
        when "gap" then gap_steps(page, group)
        when "unit"
          ["Je lis « #{page.word} » en entier.",
            "Je lis ensemble les lettres soulignées. Elles font un seul son.",
            "Dans « #{page.word} », je choisis « #{group} »."]
        when "word"
          ["Je regarde le modèle « #{group} ».", "Je compare les lettres soulignées avec le modèle.",
            "Je retrouve « #{group} » en entier dans « #{choice} »."]
        when "peer"
          ["Je lis « #{page.word} ».", "Dans ce mot, je garde « #{group} » en entier.",
            "Je retrouve les mêmes lettres dans « #{choice} »."]
        when "set"
          words = answers.values.first.map { |v| page.tiles.fetch(page.fields.first.fetch("options").index(v)) }
          ["Je cherche « #{group} » dans les quatre mots.", "Je compare les lettres soulignées avec le modèle.",
            "Je retrouve « #{group} » dans « #{words.first} » et « #{words.last} »."]
        when "pair"
          ["Sur la première ligne, je retrouve « #{group} » dans « #{choice} ».",
            "Sur la deuxième ligne, je retrouve « #{page.group(1)} » dans « #{answers.fetch('below')} ».",
            "Je relis chaque mot avec son modèle, « #{choice} » en haut et « #{answers.fetch('below')} » en bas."]
        end
      end

      def gap_steps(page, group)
        clue = page.scene
        detail = "Je mets « #{group} » dans la case vide."
        if page.nasal?
          after = page.word.partition("□").last.first
          detail = after.present? ? "Ici, j’écris « #{group} » devant le #{after.downcase}." :
            "La case est à la fin du mot. Ici, j’écris « #{group} »."
        end
        ["#{clue} Je pense au mot « #{page.restored_word} ».", detail,
          "Je relis « #{page.restored_word} ». Le morceau manquant est « #{group} »."]
      end

      def decoding_steps(page)
        check!(page.solution)
        return word_steps(page) if page.word?

        left, right = page.arrows.first
        syllable = page.arrows.first.join.downcase
        if page.pair?
          bottom = page.arrows.last.join.downcase
          return ["En haut, je réunis « #{left} » et « #{right} » pour lire « #{syllable} ».",
            "En bas, je suis la flèche et je lis « #{bottom} ».",
            "Je garde « #{syllable} » en haut. En bas, « #{answers.fetch('word')} » commence par « #{bottom} »."]
        end
        start = "Je pars de « #{left} » et je vais vers « #{right} »."
        if page.multiple?
          [start, "Je lis « #{syllable} ». En majuscules, c’est « #{syllable.upcase} ».",
            "Je retrouve « #{syllable} » dans les cases soulignées."]
        elsif answers.key?("word")
          [start, "Je réunis les deux lettres et je lis « #{syllable} ».",
            "Je retrouve « #{syllable} » au début de « #{answers.fetch('word')} »."]
        else
          [start, "Je lis les deux lettres ensemble, sans m’arrêter.", "Je choisis la syllabe « #{syllable} »."]
        end
      end

      def word_steps(page)
        part = page.parts.fetch(page.part_index)
        edge = page.part_index.zero? ? "au début" : "à la fin"
        ["Je lis « #{page.word} » de gauche à droite.",
          "Je repère « #{part.first} » et « #{part.last} » #{edge} du mot.",
          "Je lis « #{part.downcase} » #{edge} de « #{page.word} »."]
      end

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
