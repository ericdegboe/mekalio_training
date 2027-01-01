# frozen_string_literal: true

module MekaV2
  module Pupil
    # The local JSONL worker and the admin workshop replay the same events.
    # No asynchronous generation, writes or network calls in this class.
    class ContractAdapter
      VERSION = "app_sft/2"
      AGES = { "CI" => "6-7 ans", "CP2" => "7-8 ans", "CE1" => "8-9 ans",
        "CE2" => "9-10 ans", "CM1" => "10-11 ans", "CM2" => "11-12 ans" }.freeze
      MEMORY_FIELDS = {
        "current_unit" => %w[autonomy_status recent_progress previous_difficulty],
        "observed_methods" => %w[method effect context],
        "previous_observations" => %w[autonomy_status concept successful_example possible_link],
        "learning_path" => %w[activity_type student_grade discretion_instruction activity_grade]
      }.freeze
      VOICE_KEYS = Rails.root.join("config/app_sft_voice_keys.txt").read.split.freeze
      TECHNICAL = /#{VOICE_KEYS.map { |key| Regexp.escape(key) }.join("|")}|
        [{}\[\]]|app_sft\/\d+|\A[[:space:]]*(?:keep|garder|s\d+|a\d+-[a-f0-9]+)[[:space:]]*[.!]?[[:space:]]*\z/ix
      Submission = Data.define(:submitted_answer, :field_verdicts, :repere, :phase, :gestures)
      class Invalid < StandardError; end

      attr_reader :support, :screen, :submission, :response, :history, :exercise

      def self.authorized!(code)
        raise Invalid, "Exercice hors des pilotes actifs" unless AdaptiveSupport::PILOTS.values.any? { |item| item.first == code }

        item = Exercise.includes(:lesson, curriculum_unit: :grade_level).find_by(code: code)
        unless item&.training_allowed? && !item.publication_allowed? && TrainingPolicy.authorized?(item) &&
            item.revision == Meka::Exercise.digest(item.payload)
          raise Invalid, "Révision non autorisée"
        end
        item
      end

      def self.request_for(exercise)
        grade = exercise.curriculum_unit.grade_level.code
        { "version" => VERSION, "exercise_code" => exercise.code, "revision" => exercise.revision,
          "mode" => "app", "grade" => grade, "target_age" => AGES.fetch(grade), "events" => [] }
      end

      def self.call(request)
        raise Invalid, "Format de requête invalide" unless request.is_a?(Hash) && request["version"] == VERSION &&
          request["exercise_code"].is_a?(String)
        item = authorized!(request["exercise_code"])
        new(item, request).response.merge("version" => VERSION)
      rescue Invalid => e
        { "version" => VERSION, "state" => "blocked", "reason" => e.message }
      rescue StudyFlow::Stale, KeyError, ArgumentError, TypeError
        { "version" => VERSION, "state" => "blocked", "reason" => "Événement invalide ou périmé" }
      rescue AdaptiveSupport::Unavailable, ReviewEvidence::Invalid, Sources::Unavailable
        { "version" => VERSION, "state" => "blocked", "reason" => "Autorisation ou support indisponible" }
      end

      def initialize(exercise, request, theme: "light")
        @exercise, @theme, @request = exercise, theme, request
        validate_request!
        @study = ::Pupil::Study.new(curriculum_unit: exercise.curriculum_unit, exercise: exercise, seen_ids: [exercise.id])
        @task = Task.new(exercise, study: @study)
        @flow = StudyFlow.new(@study, theme: theme)
        @support = AdaptiveSupport.for(@task, @study, theme: theme)
        raise Invalid, "Support indisponible" unless @support && !@task.audio_blocked?
        @screen = PublicScreen.new(@support)
        @prefix = request.except("events").merge("events" => [])
        @history = []
        @response = pupil_state
        request.fetch("events").each { |event| advance(event) }
      end

      def advance(event)
        raise StudyFlow::Stale unless event.is_a?(Hash)
        state = @response.fetch("state")
        @response = case [state, event["type"]]
        when %w[student gesture]
          allowed!(event, %w[type action values])
          support.act!(event["action"], values: event.fetch("values"))
          pupil_state
        when %w[student submission]
          submit(event)
        when %w[decision_support decision_support]
          decide(event)
        when %w[tutor tutor]
          speak(event)
        else
          raise Invalid, "Événement hors phase"
        end
        @prefix.fetch("events") << event
        @response
      end

      private

      def validate_request!
        allowed!(@request, %w[version exercise_code revision mode grade target_age events student_memory])
        raise Invalid, "Version ou révision incompatible" unless @request["version"] == VERSION &&
          @request["exercise_code"] == exercise.code && @request["revision"] == exercise.revision
        raise Invalid, "Liste d’événements invalide" unless @request["events"].is_a?(Array)
        grade = @request.fetch("grade")
        raise Invalid, "Classe ou âge invalide" unless AGES.key?(grade) && @request["target_age"] == AGES[grade]
        memory = @request["student_memory"]
        raise Invalid, "Mode inconnu" unless %w[app app_memory].include?(@request["mode"])
        if @request.key?("student_memory")
          raise Invalid, "Mémoire hors contrat" unless @request["mode"] == "app_memory" && memory.is_a?(Hash) && memory.present?
          validate_memory!(memory)
        end
        level = exercise.curriculum_unit.grade_level.code
        path = memory&.dig("learning_path")
        return if grade == level && !path
        raise Invalid, "Parcours incompatible" unless path && path["activity_type"] == "prerequisite_review" &&
          path["student_grade"] == grade && path["activity_grade"] == level && AGES.keys.index(grade) > AGES.keys.index(level)
      end

      def validate_memory!(memory)
        banned = TrainingPolicy.exclusions.to_a + TrainingPolicy.proposal.fetch("memory_probe").keys
        memory.each do |name, values|
          permitted = MEMORY_FIELDS.fetch(name)
          if %w[observed_methods previous_observations].include?(name)
            raise Invalid, "Liste mémoire invalide" unless values.is_a?(Array)
          else
            values = [values]
          end
          raise Invalid, "Liste mémoire vide" if values.empty?
          values.each do |entry|
            raise Invalid, "Donnée mémoire invalide" unless entry.is_a?(Hash) && entry.present? && (entry.keys - permitted).empty? &&
              entry.values.all? { |v| v.is_a?(String) && v.present? }
            if entry.key?("autonomy_status") && !%w[independent assisted struggling].include?(entry["autonomy_status"])
              raise Invalid, "Statut d’autonomie invalide"
            end
            if entry.key?("effect") && !%w[effective ineffective].include?(entry["effect"])
              raise Invalid, "Effet invalide"
            end
            entry.each_value do |value|
              text = value.upcase
              raise Invalid, "Donnée mémoire invalide" if banned.any? { |code| text.include?(code) }
            end
          end
        end
      end

      def allowed!(event, keys)
        raise Invalid, "Champ inattendu" if (event.keys - keys).any?
      end

      def pupil_state(alert = nil)
        { "state" => "student", "screen" => screen.pupil(submission), "alert" => alert }.compact
      end

      def submit(event)
        allowed!(event, %w[type fields evidence_source gestures])
        raise StudyFlow::Stale if event.key?("gestures") && event["gestures"] != []
        proof = submitted_evidence(event)
        answer = screen.decode(event.fetch("fields"))
        phase = @study.phase
        result = @flow.assess(@task, answer, repere: proof, previous: @submission)
        case result.fetch(:status)
        when "manquant", "a_preciser", "estime", "duplicate"
          return pupil_state(@task.submission_notice(result))
        when "juste", "incorrect", "partiel"
          @submission = Submission.new(answer, result.fetch(:fields), proof, phase, support.gestures)
        else
          raise Invalid, "Réponse à revoir"
        end
        @facts = TurnContext.new(@study, @task, theme: @theme, support: support).call(
          answer: answer, result: result, repere: proof, mode: @flow.guidance_mode, threshold: @flow.threshold)
        next_turn(event, result[:supplement])
      end

      def submitted_evidence(event)
        return unless event.key?("evidence_source")

        source = event["evidence_source"]
        raise StudyFlow::Stale unless @study.phase == "proof" && PublicScreen::PROOF.key?(source)

        source == "instruction" ? "consigne" : source
      end

      def next_turn(event, supplement)
        turn = screen.tutor_turn(@facts, @request, history)
        speaking = { "state" => "tutor", "turn" => turn }
        return speaking if supplement || turn.dig("app_context", "expected_mode") != "guide"

        options = support.options
        return speaking if options.empty?

        ref = Meka::Exercise.digest([@prefix, event, turn, options])
        { "state" => "decision_support", "decision_ref" => ref, "turn" => turn, "options" => options }
      end

      def decide(event)
        allowed!(event, %w[type decision_ref choice])
        raise Invalid, "Décision périmée" unless event["decision_ref"] == response.fetch("decision_ref")
        raise Invalid, "Options modifiées" unless response.fetch("options") == support.options
        choice = event.fetch("choice")
        raise Invalid, "Support non proposé" unless response.fetch("options").any? { |opt| opt["ref"] == choice }
        previous = support.description unless choice == "keep"
        support.choose!(choice)
        { "state" => "tutor", "turn" => screen.tutor_turn(@facts, @request, history, previous: previous) }
      end

      def speak(event)
        allowed!(event, %w[type text])
        text = event.fetch("text")
        raise Invalid, "Voix absente" unless text.is_a?(String) && text.present?
        raise Invalid, "Commande dans la voix" if text.match?(TECHNICAL)
        turn = response.fetch("turn")
        ctx = turn.fetch("app_context")
        if (steps = ctx["visual_steps"])
          raise Invalid, "Une phrase est requise par étape" unless text.strip.split(/(?<=[.!?])\s+/).size == steps.size
        end
        @history << { "turn" => history.size + 1, "student_answer" => turn["student_answer"],
          "tutor_message" => text }.merge(ctx.slice("current_support", "observed_actions", "field_verdicts"))
        if ctx.fetch("expected_mode") == "guide"
          pupil_state
        else
          { "state" => "finished", "expected_mode" => ctx["expected_mode"] }
        end
      end
    end
  end
end
