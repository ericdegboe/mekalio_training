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
        estimation = Pupil::Estimation.for(@exercise.payload, nil) if @mode == :hint
        return estimation.hints(@field) if estimation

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
        result = narrated_answer(task, correction, steps)
        messages = (steps + (result.is_a?(String) ? [result] : solution)).uniq
        return messages unless listening

        messages.reject { |line| task.visible_text(line) != line.strip }
      end

      # A pair selected in either order is still presented in story order.
      # Leave authored answers and explicitly ordered tasks untouched.
      def narrated_answer(task, correction, steps)
        answer = correction["answer"].presence
        return answer unless task.fields.one? && task.fields.first["type"] == "selection_multiple"

        pair = correction.dig("controls", 0, "reference")
        return answer unless pair.is_a?(Array) && pair.size == 2 && pair.all?(String)
        return answer unless answer == "« #{pair.join(' » et « ')} »."

        story = steps.join(" ")
        return answer unless pair.all? { |phrase| story.include?(phrase) }

        "« #{pair.sort_by { |phrase| story.index(phrase) }.join(' » et « ')} »."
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
