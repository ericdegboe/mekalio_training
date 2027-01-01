module MekaV2
  module Pupil
    class StudyFlow
      class Stale < StandardError; end
      NATIVE_GESTURES = %w[move piece dot fill-cup mark pour step trace reset-board].freeze
      THRESHOLDS = { "qcm_2" => 2, "qcm_3_4" => 3, "ouvert_maths" => 4 }.freeze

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

      def submit(token, answer, gestures: [], repere: nil)
        study.with_lock do
          task = Task.new(study.presented_exercise, study: study)
          phase = study.phase
          study.consume!(token)
          repere = valid_evidence_source(repere)
          result = assess(task, answer, gestures: gestures, repere: repere)
          study.save!
          record(task, phase, answer: answer, result: result, repere: repere) unless result[:status] == "estime"
          result
        end
      end

      # A submission has the same semantics for a real study and an unsaved
      # study replayed by the local adapter. Persistence belongs to submit.
      def assess(task, answer, gestures: [], repere: nil)
        raise Stale unless %w[exercise proof].include?(study.phase) && !task.audio_blocked?
        if task.estimation&.pending?
          choice = answer["idee"]
          raise Stale unless Estimation::OPTIONS.include?(choice)

          # An estimate is an observation. Only the comparison and gap
          # chosen after seeing the measurement are graded.
          study.observations = ["estimation:#{choice}"]
          return { status: "estime" }
        end
        unless gestures.empty? || SealedReader.exercise_route(study.exercise) || AdaptiveSupport.for(task, study, theme: @theme)
          study.observations = (study.observations + gestures.select { |gesture| NATIVE_GESTURES.include?(gesture) }).last(24)
        end
        result = if study.phase == "proof" && !valid_evidence_source(repere)
          { status: "a_preciser", message: "Choisis d’abord où chercher ton indice." }
        elsif (field = task.invalid_choice_count(answer))
          { status: "a_preciser", message: "Coche exactement #{task.selection_count(field)} réponses." }
        else
          Grading.grade(task.exercise.payload, answer)
        end
        case result[:status]
        when "juste"
          study.phase = "summary"
          study.completed_ids |= [study.exercise_id, *study.analogue_for_ids]
          study.analogue_for_ids = []
        when "incorrect", "partiel"
          study.errors_count += 1
          study.focus_field = result[:fields].key("incorrect")
          if binary?
            study.phase = study.errors_count == 1 ? "proof" : "demonstration"
          elsif study.errors_count >= threshold
            study.phase = "demonstration"
          end
        when "revue", "bloque"
          study.phase = "review"
        end
        result
      end

      def advance(token)
        study.with_lock do
          audio_blocked = study.phase == "exercise" && Task.new(study.presented_exercise).audio_blocked?
          raise Stale unless %w[demonstration summary review].include?(study.phase) || audio_blocked
          study.consume!(token)
          unless study.phase == "summary"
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

      def valid_evidence_source(value)
        value if study.phase == "proof" && %w[consigne support].include?(value)
      end

      def answer_format = Task.new(study.presented_exercise).answer_format

      def record(task, phase, answer:, result:, repere:)
        mode = guidance_mode
        support = AdaptiveSupport.for(task, study, theme: @theme)
        if support && @tutor.adapter_name == "static_baseline"
          return if answer.nil? || !%w[juste incorrect partiel].include?(result[:status])

          original = study.observations
          begin
            support.board
            guide = PracticeTutor.new(support)
            if %i[hint proof].include?(mode) && support.options.any?
              support.choose!(guide.choose(answer, result, study.last_submission))
            end
            messages = guide.words(PublicScreen::MODES.fetch(TurnContext::MODES.fetch(mode, "GUIDER")), result[:fields])
            study.save! if study.changed?
          rescue AdaptiveSupport::Unavailable, Stale
            # A missing board must not cost the child a turn. Fall back to
            # the usual guidance, without recording a fictitious change.
            study.observations = original
            support = nil
          end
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
