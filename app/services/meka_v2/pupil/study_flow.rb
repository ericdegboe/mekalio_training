module MekaV2
  module Pupil
    class StudyFlow
      class Stale < StandardError; end
      NATIVE_GESTURES = %w[move piece dot fill-cup mark pour step trace reset-board].freeze
      THRESHOLDS = { "qcm_2" => 2, "qcm_3_4" => 3, "ouvert_maths" => 4 }.freeze
      MAX_SUPPLEMENTS = 2

      def self.start(profile, unit)
        profile.with_lock do
          profile.studies.find_or_create_by!(curriculum_unit: unit) do |study|
            exercises = Programme.exercises(unit)
            study.exercise = exercises.where.not(Voice.blocked_sql).first!
            study.seen_ids = [study.exercise_id]
          end
        end
      end

      def initialize(study, theme: "light", tutor: Tutor.new)
        @study, @theme, @tutor = study, theme, tutor
      end

      def submit(token, answer, gestures: [], repere: nil, draft: nil)
        study.with_lock do
          task = Task.new(study.presented_exercise, study: study)
          phase = study.phase
          study.consume!(token)
          if draft
            support = AdaptiveSupport.for(task, study, theme: @theme)
            raise Stale unless support
            support.write_draft!(draft)
          end
          repere = valid_evidence_source(repere)
          result = assess(task, answer, gestures: gestures, repere: repere, support: support)
          study.save!
          unless %w[estime duplicate].include?(result[:status])
            record(task, result[:supplement] ? "supplement" : phase, answer: answer, result: result, repere: repere)
          end
          result
        end
      end

      # A submission has the same semantics for a real study and an unsaved
      # study replayed by the local adapter. Persistence belongs to submit.
      def assess(task, answer, gestures: [], repere: nil, previous: nil, support: nil)
        raise Stale unless study.answering? && !task.audio_blocked?
        return estimate(answer) if task.estimation&.pending?

        keep_native_actions(task, gestures)
        repeated = repeated_submission(task, answer, previous, support)
        return repeated if repeated

        result = grade_submission(task, answer, repere)
        case result[:status]
        when "juste" then complete
        when "incorrect", "partiel" then register_error(result[:fields])
        when "revue", "bloque" then study.phase = "review"
        end
        result
      end

      def advance(token)
        study.with_lock do
          audio_blocked = study.phase == "exercise" && Task.new(study.presented_exercise).audio_blocked?
          raise Stale unless %w[demonstration summary review].include?(study.phase) || audio_blocked
          study.consume!(token)
          # The final attempt already carries the demonstration or conclusion.
          if audio_blocked || study.phase == "review"
            record(Task.new(study.presented_exercise, study: study), study.phase, answer: nil, result: {}, repere: nil)
          end
          if study.phase == "demonstration"
            begin_analogue
          else
            advance_exercise(skip_unavailable_audio: audio_blocked)
          end
          study.save!
        end
      end

      def binary? = answer_format == "qcm_2"

      def threshold = THRESHOLDS.fetch(answer_format)

      def guidance(task)
        turn = study.last_submission
        return turn.tutor_messages if turn

        mode = guidance_mode
        return [] unless mode

        context = TurnContext.new(study, task, theme: @theme).call(answer: nil, result: {}, repere: nil, mode: mode, threshold: threshold)
        @tutor.call(exercise: task.exercise, field: study.focus_field, mode: mode, **context)
      end

      def guidance_mode
        { "demonstration" => :demonstration, "proof" => :proof, "summary" => :transmission,
          "mastered" => :transmission, "review" => :review }[study.phase] || (:hint if study.errors_count.positive?)
      end

      private

      attr_reader :study

      # Choosing an estimate is an observation. Only the comparison
      # and the difference are graded once the measurement is public.
      def estimate(answer)
        choice = answer["idee"]
        raise Stale unless Estimation::OPTIONS.include?(choice)

        study.observations = ["estimation:#{choice}"]
        { status: "estime" }
      end

      def keep_native_actions(task, gestures)
        return if gestures.empty? || SealedReader.exercise_route(study.exercise)
        return if AdaptiveSupport.for(task, study, theme: @theme)

        study.observations = (study.observations + gestures.select { |gesture| NATIVE_GESTURES.include?(gesture) }).last(24)
      end

      def grade_submission(task, answer, repere)
        if study.phase == "proof" && !valid_evidence_source(repere)
          { status: "a_preciser", message: "Choisis d’abord où chercher ton indice." }
        elsif (field = task.invalid_choice_count(answer))
          { status: "a_preciser", message: "Coche exactement #{task.selection_count(field)} réponses." }
        else
          Grading.grade(task.exercise.payload, answer)
        end
      end

      def complete
        study.phase = "summary"
        study.completed_ids |= [study.exercise_id, *study.analogue_for_ids]
        study.analogue_for_ids = []
      end

      def register_error(fields)
        @supplements = 0
        study.errors_count += 1
        study.focus_field = fields.key("incorrect")
        if binary?
          study.phase = study.errors_count == 1 ? "proof" : "demonstration"
        elsif study.errors_count >= threshold
          study.phase = "demonstration"
        end
      end

      # A new token or view is not a new answer. A new mark is evidence
      # for guidance, never a new grade or a reason to change the view.
      def repeated_submission(task, answer, previous, support)
        return unless study.phase == "exercise" && study.errors_count.positive?
        support ||= AdaptiveSupport.for(task, study, theme: @theme)
        return unless support&.notebook_page

        previous ||= study.last_submission if study.persisted?
        return unless previous && %w[exercise supplement].include?(previous.phase)
        return unless support.notebook_page.same_answer?(previous.submitted_answer, answer)

        if (support.gestures - Array(previous.gestures)).empty?
          return { status: "duplicate", message: support.notebook_page.duplicate_message }
        end

        if supplement_count >= MAX_SUPPLEMENTS
          return { status: "duplicate", message: "Ton brouillon est gardé. Change ta réponse pour réessayer." }
        end
        @supplements += 1
        fields = previous.field_verdicts
        { status: fields.value?("juste") ? "partiel" : "incorrect", fields: fields, supplement: true }
      end

      # Each HTTP request starts a new flow. Replays keep the same one.
      def supplement_count
        @supplements ||= study.persisted? ? recent_supplements : 0
      end

      def recent_supplements
        phases = study.turns.order(turn_index: :desc).limit(MAX_SUPPLEMENTS).pluck(:phase)
        phases.take_while { |phase| phase == "supplement" }.size
      end

      def valid_evidence_source(value)
        value if study.phase == "proof" && %w[consigne support].include?(value)
      end

      def answer_format = Task.new(study.presented_exercise).answer_format

      def record(task, phase, answer:, result:, repere:)
        mode = guidance_mode
        support = AdaptiveSupport.for(task, study, theme: @theme)
        if support && @tutor.adapter_name == "static_baseline"
          return if answer.nil? || !%w[juste incorrect partiel].include?(result[:status])

          support, messages = guide_locally(support, mode, answer, result)
        end
        context = TurnContext.new(study, task, theme: @theme, support: support).call(answer: answer, result: result,
          repere: repere, mode: mode, threshold: threshold)
        messages ||= @tutor.call(exercise: task.exercise, field: study.focus_field, mode: mode,
          reasons: result.fetch(:reasons, {}), **context)
        study.turns.create!(context.slice(:mode_attendu, :numero_erreur, :submitted_answer,
          :verdict_deterministe, :field_verdicts, :approches_deja_essayees, :outils_disponibles, :gestures).merge(
            exercise_id: study.exercise_id, turn_index: study.turns.maximum(:turn_index).to_i + 1,
            phase: phase, repere: repere, tutor_messages: messages, tutor_adapter: @tutor.adapter_name))
      end

      def guide_locally(support, mode, answer, result)
        original = study.observations
        guide = support.tutor
        if !result[:supplement] && %i[hint proof].include?(mode) && support.options.any?
          support.choose!(guide.choose(answer, result, study.last_submission))
        end
        messages = guide.words(PublicScreen::MODES.fetch(TurnContext::MODES.fetch(mode, "GUIDER")),
          result[:fields], answer: answer, reasons: result.fetch(:reasons, {}))
        study.save! if study.changed?
        [support, messages]
      rescue AdaptiveSupport::Unavailable, Stale
        # A missing board must not cost the child a turn. Return to the last
        # usable view without recording a fictitious change.
        study.observations = original
        [nil, nil]
      end

      def begin_analogue
        available = Programme.exercises(study.curriculum_unit).where.not(Voice.blocked_sql)
        candidates = available.where.not(id: study.seen_ids)
        partner = study.exercise.paired_exercise
        pair = available.find_by(id: partner.id) if partner
        # Maths and CT prescribe a peer. Present it in its original edition
        # first, then a checked edition of that peer if already seen. Reading
        # supplies the seed for a new version of the current model instead.
        fresh = pair if pair && !study.seen_ids.include?(pair.id)
        if !study.analogue && !fresh && (!partner || pair)
          target = pair || study.exercise
          if (variant = Analogue.resolve(target))
            study.analogue_for_ids |= [study.exercise_id] if pair
            assign_exercise(target, analogue: true)
            study.resolved_variant = variant
            return
          end
        end

        family = study.exercise.template_payload["family"]
        fresh ||= candidates.where("template_payload->>'family' = ?", family).first || candidates.first
        if fresh
          study.analogue_for_ids |= [study.exercise_id]
          assign_exercise(fresh, analogue: true)
        else
          study.phase = "review"
        end
      end

      def advance_exercise(skip_unavailable_audio:)
        return if study.phase == "review"

        remaining = Programme.exercises(study.curriculum_unit).where.not(id: study.seen_ids)
        if skip_unavailable_audio
          unavailable = remaining.select { |exercise| Task.new(exercise).audio_blocked? }
          study.seen_ids |= unavailable.map(&:id)
          remaining = remaining.where.not(id: unavailable.map(&:id))
        end

        next_exercise = remaining.first
        if next_exercise
          assign_exercise(next_exercise, analogue: false)
        else
          study.phase = study.completed_ids.size == study.seen_ids.size ? "mastered" : "review"
        end
      end

      def assign_exercise(exercise, analogue:)
        study.exercise = exercise
        study.phase = "exercise"
        study.analogue = analogue
        study.errors_count = 0
        study.focus_field = nil
        study.observations = []
        study.resolved_variant = nil
        study.seen_ids |= [exercise.id]
      end
    end
  end
end
