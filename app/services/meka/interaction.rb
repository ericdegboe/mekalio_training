# frozen_string_literal: true

module Meka
  # Adapts a catalogue scene to the controls available in the pupil application.
  # The private target never supplies the list of actions. When the source is
  # ambiguous, keep the answer for review instead of issuing a guessed verdict.
  class Interaction
    attr_reader :public_spec

    def initialize(raw)
      if raw.is_a?(Exercise)
        load_contract(raw)
        return
      end
      @raw = raw
      @scene = raw.fetch("scene_visible", raw["scene"]).to_s
      @question = raw["consigne"].to_s
      @expected = raw["reponse"].to_s.strip
      @subject = raw["code"].to_s.split("-")[1]
      @public_spec = build_spec.freeze
    end

    def grade(answer)
      raise ArgumentError unless answer.is_a?(Hash)
      kind = public_spec.fetch(:kind)
      keys = case kind
      when "select" then %w[start end]
      when "widget" then %w[selected]
      when "choice", "order" then [kind]
      else %w[text]
      end
      keys << "text" if public_spec[:explain]
      raise ArgumentError unless answer.size == keys.size && keys.all? { |key| answer.key?(key) }
      validate_text!(answer["text"], %w[number date].include?(kind) ? 80 : 1200) if keys.include?("text")

      matches = case kind
      when "number", "date" then @quantity.matches?(answer.fetch("text"))
      when "choice" then option(answer.fetch("choice")) == @expected
      when "order" then picked(answer.fetch("order"), complete: true) == @order
      when "widget" then picked(answer.fetch("selected"), complete: false)
      when "select" then segment(answer.fetch("start"), answer.fetch("end")) == @expected
      end
      return "review" if public_spec[:manual]
      matches ? "correct" : "incorrect"
    end

    private

    # Reconstruct a judge from the immutable V2 contract alone. The exported
    # gesture and its options are authoritative, never guessed a second time.
    def load_contract(exercise)
      raise ArgumentError unless exercise.source[:kind] == "catalogue" && exercise.practice?
      stage = exercise.steps.last
      @scene = stage.fetch(:scene)
      @question = stage.fetch(:prompt)
      @expected = exercise.correction.fetch(:answer).strip
      @public_spec = exercise.primary_field
      case public_spec.fetch(:kind)
      when "number", "date"
        @quantity = Quantity.build(@expected, @scene, @question)
        raise ArgumentError unless @quantity && @quantity.kind == public_spec[:kind] && @quantity.unit == public_spec[:unit]
      when "order"
        @order = exercise.correction[:order] || @expected.split(/\s*•\s*/)
        raise ArgumentError unless @order.tally == public_spec.fetch(:options).tally
      end
    end

    def build_spec
      # A two-part reveal or a concealed text must not create an action from a
      # future or hidden scene.
      return free_text if @raw["etapes"] || @raw["masquer_apres_lecture"]

      case @raw["modalite_app"]
      when "ordre_cartes" then order_spec
      when "clic_choix" then choice_spec
      when "clic_zone_texte" then selection_spec
      when "manipulation_widget" then widget_spec
      when "saisie_clavier" then number_or_text
      else free_text
      end
    end

    def free_text
      spec = { kind: "text", manual: true }
      if @raw["modalite_app"] != "saisie_clavier" || !@question.strip.empty?
        spec[:instruction] = "Ici, écris ta réponse. Si un outil manque, décris ce que tu ferais."
      end
      spec
    end

    def number_or_text
      return free_text if %w[READ CT].include?(@subject) || explanation?
      @quantity = Quantity.build(@expected, @scene, @question)
      return free_text unless @quantity
      { kind: @quantity.kind, unit: @quantity.unit }.compact
    end

    def explanation?
      @question.count("?") > 1 || @question.match?(/\b(?:expliqu\p{L}*|justifi\p{L}*|démontre|argumente|prouve|rédige|calcul inverse)\b/i)
    end

    def valid_options?(options)
      options.is_a?(Array) && options.size.between?(2, 32) &&
        options.all? { |s| s.is_a?(String) && s.match?(/[^[:space:]]/) && s.length <= 500 }
    end

    def order_spec
      options = @raw["options"]
      order = @raw["ordre"]
      if !options && !order && (cards = @scene.match(/\ACartes\s*·\s*(.+)\z/i))
        options = cards[1].split(/\s*•\s*/)
        return free_text unless valid_options?(options) && options.all? { |s| s.match?(/\A\d+\z/) }
        direction = @question[/plus (petit au plus grand|grand au plus petit)/i, 1]
        return free_text unless direction
        order = options.sort_by(&:to_i)
        order.reverse! if direction.match?(/\Agrand/i)
        return free_text unless order == @expected.split(/\s*•\s*/)
      end
      return free_text unless valid_options?(options) && valid_options?(order) && options.tally == order.tally
      @order = order
      return free_text if explanation?
      { kind: "order", options: options }
    end

    def choice_spec
      options = @raw["options"] || explicit_choices
      return number_or_text unless options
      return free_text unless valid_options?(options) && options.uniq.length == options.length
      spec = { kind: "choice", options: options }
      spec[:explain] = true if explanation? || @subject == "CT"
      spec[:manual] = true if spec[:explain] || !options.include?(@expected)
      spec
    end

    def explicit_choices
      return if @subject != "MATH"
      signs = @question.scan(/[<>=]/)
      return signs if signs.sort == %w[< = >]
      return %w[pair impair] if @question.match?(/\bpair ou impair\b/i)
      if (list = @question.match(/\bparmi\s+([^?]+?)\s*\?\z/i))
        return list[1].split(/\s*,\s*|\s+(?:et|ou)\s+/)
      end
      # Inversion marks a yes/no question only in the absence of alternatives.
      if !@question.match?(/\b(?:ou|que|qui|quel|quelle|quels|quelles|combien|où|comment|pourquoi)\b/i) &&
          @question.match?(/-(?:t-)?(?:il|elle|ils|elles|on|ce)\b/i)
        %w[oui non]
      end
    end

    def selection_spec
      return free_text if @scene.strip.empty? || Array(@raw["groupes"]).size > 1
      # Only whole words are clickable. Derive the hit areas once, here, so
      # that the browser and a synthetic client have exactly the same choices.
      ranges = []
      cursor = 0
      @scene.each_grapheme_cluster do |cluster|
        unless cluster.match?(/\A[[:space:]«“"'’(\[.,:;?!…»”)\]]/)
          if ranges.last&.last == cursor
            ranges.last[1] += cluster.length
          else
            ranges << [cursor, cursor + cluster.length]
          end
        end
        cursor += cluster.length
      end
      return free_text if ranges.empty?
      single = @question.match?(/\b(?:le|un|ce) mot\b/i) && !@question.match?(/\bmots\b/i)
      spec = { kind: "select", ranges: ranges, selection: single ? "word" : "range" }
      # A unique spelling in the key does not prove that only one word
      # contains the target sound. Without a complete set of accepted spans
      # keep the pointing gesture, but never count it as a reading error.
      if @subject == "READ" && @question.match?(/\b(?:(?:le|du|ce|un|les|des|ces|même) sons?|phonèmes?|graphèmes?|syllabes?)\b/i)
        spec.merge!(manual: true, instruction: "Tu pourras comparer ton choix avec un exemple, sans note.")
        spec[:explain] = true if explanation?
        return spec
      end
      start = @scene.index(@expected)
      if explanation? || @expected.empty? || !start || @scene.scan(@expected).size != 1 ||
          (single && !ranges.include?([start, start + @expected.length])) ||
          !ranges.any? { |a, _| a == start } || !ranges.any? { |_, b| b == start + @expected.length }
        spec.merge!(manual: true, explain: true)
      end
      spec
    end

    # Only controls explicitly identifiable on the displayed support are
    # interactive. Free explanations and the associated actions stay together.
    def widget_spec
      return number_or_text unless @subject == "CT"
      if (range = @scene.match(/enveloppes numérotées de 1 à (\d+)\b/i)) && !@question.match?(/nombre parmi/i)
        count = range[1].to_i
        return free_text unless count.between?(2, 32)
        options = (1..count).map { |i| "Enveloppe #{i}" }
      elsif @scene.match?(/cartes du jeu/i)
        options = @scene.scan(/\b\d+\s+\p{L}+\s+sur fond\s+\p{L}+/i)
      else
        options = @scene.scan(/n°\s*\d+\s*—\s*[^·.\n]+/i).map(&:strip)
      end
      return free_text unless valid_options?(options) && options.uniq == options
      { kind: "widget", options: options, instruction: "Sélectionne les éléments qui conviennent.",
        explain: true, manual: true }
    end

    def validate_text!(text, limit)
      raise ArgumentError unless text.is_a?(String) && text.valid_encoding? && text.length.between?(1, limit)
      raise ArgumentError if text.match?(/[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]/) || !text.match?(/[^[:space:]\p{Cf}]/)
    end

    def option(index)
      choices = public_spec.fetch(:options)
      raise ArgumentError unless index.is_a?(Integer) && index.between?(0, choices.size - 1)
      choices.fetch(index)
    end

    def picked(indices, complete:)
      count = public_spec.fetch(:options).length
      raise ArgumentError unless indices.is_a?(Array) && indices.length.between?(complete ? count : 1, count)
      raise ArgumentError unless indices.uniq == indices
      indices.map { |index| option(index) }
    end

    # The browser sends Unicode codepoint offsets, with an exclusive right
    # boundary. Never split a grapheme such as e + accent or an emoji sequence.
    def segment(first, last)
      raise ArgumentError unless first.is_a?(Integer) && last.is_a?(Integer) && first >= 0 && first < last && last <= @scene.length
      ranges = public_spec.fetch(:ranges)
      raise ArgumentError if public_spec[:selection] == "word" && !ranges.include?([first, last])
      raise ArgumentError unless ranges.any? { |a, _| a == first } && ranges.any? { |_, b| b == last }
      @scene[first...last]
    end
  end
end
