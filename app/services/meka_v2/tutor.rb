module MekaV2
  class Tutor
    def initialize(adapter: StaticBaseline)
      @adapter = adapter
    end

    def adapter_name = @adapter.name.demodulize.underscore

    def call(exercise:, field:, mode:, reasons: {}, **context)
      unless @adapter == StaticBaseline
        unit = exercise.curriculum_unit
        return @adapter.new(**context, exercise_code: exercise.payload.fetch("code", exercise.code),
          unit_code: unit.code, subject: unit.subject, format_exercice: Pupil::Task.new(exercise).answer_format,
          reasons: reasons).call
      end

      messages = StaticBaseline.new(exercise: exercise, field: field, errors: context.fetch(:numero_erreur),
        mode: mode, reasons: reasons).call
      # A fallback for a broken quotation must never reveal the answer
      # in a hint or a hidden listening transcript.
      explanation = ""
      if mode == :demonstration
        text = exercise.payload.dig("correction", "explanation").to_s.strip
        explanation = text if Pupil::Task.new(exercise).visible_text(text) == text
      end
      Meka::PupilCorrection.new(answer: "", explanation: explanation, steps: messages).display(demonstrated: true).fetch(:steps)
    end

    class StaticBaseline
      FRACTION_HINT = "Ta fraction a la bonne valeur. Divise le numérateur et le dénominateur par un même nombre pour la simplifier."

      def initialize(exercise:, field:, errors:, mode:, reasons:)
        @exercise, @field, @errors, @mode, @reasons = exercise, field, errors, mode, reasons
      end

      def call
        case @mode
        when :hint
          return [FRACTION_HINT] if @reasons.value?(:reduce)

          [hints.fetch(@errors - 1, default_hint)]
        when :proof then [hints.first || default_hint]
        when :demonstration
          @reasons.value?(:reduce) ? [FRACTION_HINT, *demonstration] : demonstration
        when :transmission then ["Tu as trouvé la réponse.", notion]
        when :review then [course_rule]
        else []
        end
      end

      private

      def strategy
        @strategy ||= begin
          candidates = @exercise.possible_errors
          item = candidates.find { |e| @field && Array(e.applies_when).include?(@field) } || candidates.first
          item&.strategy || {}
        end
      end

      def hints
        # The initial guess is never graded. At this point the pupil has
        # seen the measurement, so the catalogue's pre-measure cues no longer apply.
        if @exercise.payload["unit"] == "M-CE1-M05" && @mode == :hint
          if @field == "ecart"
            return ["Compare la mesure et l’idée la plus proche dans la même unité.",
              "Pour trouver l’écart, enlève la plus petite valeur de la plus grande.",
              "Vérifie en ajoutant ton écart à la plus petite valeur. Retrouves-tu la plus grande ?"]
          end
          return ["Compare chaque idée à la mesure obtenue. Tu peux changer d’avis.",
            "Regarde les unités avant de comparer les nombres.",
            "Cherche l’écart pour chaque idée. Laquelle a le plus petit écart ?"]
        end

        lines = Array(strategy["hints"]).grep(String).reject(&:blank?)
        return lines unless @exercise.code.start_with?("M-")

        lines.map { |line| Pupil::PaperWork::HINTS.fetch(line, line) }
      end

      def default_hint = "Relis la question. Repère ce que tu dois trouver."

      def notion
        correction = @exercise.payload["correction"] || {}
        correction["explanation"].presence || strategy.dig("analogue", "principle").presence || course_rule
      end

      def course_rule
        lesson = @exercise.lesson
        lesson.autonomy_contract.dig("native_course", "rule").presence || lesson.representations["rule"].presence ||
          lesson.representations["abstract"].presence || @exercise.curriculum_unit.objective
      end

      def demonstration
        correction = @exercise.payload.fetch("correction")
        steps = Array(correction["steps"]).grep(String).reject(&:blank?)
        if @exercise.curriculum_unit.code == "R-CM1-T07"
          steps = Pupil::ReadingDocument.book_steps(steps, @exercise.payload.dig("steps", 0, "data"))
        end
        # Some worked examples quote the audio options verbatim. In that case
        # use the lesson's strategy together with the public choice numbers.
        task = Pupil::Task.new(@exercise)
        listening = task.reading? && task.clips.any?
        steps = [] if listening && steps.any? { |step| task.visible_text(step) != step.strip }
        steps = Array(strategy.dig("demonstration", "guidance")).grep(String) if steps.empty?
        result = correction["answer"].presence
        if @exercise.code == "R-CE1-C02-E05" && result.is_a?(String)
          # An unordered selection can be stored in either order. Present
          # the same two quotations in the order of the narrated steps.
          actions = correction.dig("controls", 0, "reference")
          if actions.is_a?(Array) && actions.size == 2 && result == "« #{actions.join(' » et « ')} »."
            story = steps.join(" ")
            if actions.all? { |action| story.include?(action) }
              result = "« #{actions.sort_by { |action| story.index(action) }.join(' » et « ')} »."
            end
          end
        end
        messages = (steps + (result.is_a?(String) ? [result] : solution)).uniq
        return messages unless listening

        messages.reject { |line| task.visible_text(line) != line.strip }
      end

      def solution
        fields = @exercise.payload.dig("interaction", "fields").index_by { |field| field.fetch("id") }
        @exercise.payload.dig("correction", "controls").filter_map do |control|
          next unless control["mode"] == "automatique"
          field = fields.fetch(control.fetch("field"))
          answer = control["reference"]
          if field["indexing"] == "position_zero" && answer.is_a?(Array)
            answer = answer.map { |index| field.fetch("options")[index] }
          end
          answer = answer.flatten.join(" puis ") if answer.is_a?(Array)
          answer = control["model"] if answer.blank? && control["rule"] == "expression_structuree"
          next if answer.blank?
          "#{field.fetch('label').sub(/[?\s]+\z/, '')} : #{answer}."
        end
      end
    end
  end
end
