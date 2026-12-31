# frozen_string_literal: true

module MekaV2
  module Pupil
    # The local JSONL worker and the admin workshop replay the same events.
    # No asynchronous generation, writes or network calls in this class.
    class ContractAdapter
      VERSION = "app_sft/1"
      AGES = { "CI" => "6-7 ans", "CP2" => "7-8 ans", "CE1" => "8-9 ans",
        "CE2" => "9-10 ans", "CM1" => "10-11 ans", "CM2" => "11-12 ans" }.freeze
      MEMORY_FIELDS = {
        "situation_unite_courante" => %w[statut_autonomie progres_recent difficulte_anterieure],
        "methodes_observees" => %w[methode effet contexte],
        "observations_anterieures" => %w[statut_autonomie notion exemple_reussi lien_possible],
        "contexte_parcours_harness" => %w[type_activite classe_eleve consigne_discretion niveau_activite]
      }.freeze
      TECHNICAL = /[{}\[\]]|decision_support|ref_decision|support_actuel|support_precedent|etapes_visuelles|
        gestes_observes|reponses_autorisees|repere_requis|outils_disponibles|contexte_app|mode_attendu|
        verdict_deterministe|prive_professeur|field_verdicts|memoire_enfant|historique_tours|type_partiel|
        nombre_attendu|nombre_de_choix|selection_multiple|date_calendaire|texte_libre|gestes_natifs_autorises|
        reponse_eleve|approches_deja_essayees|choix_disponibles|\A\s*(?:garder|s\d+|a\d+-[a-f0-9]+)\s*[.!]?\s*\z/ix
      Submission = Data.define(:submitted_answer, :field_verdicts, :repere)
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
          "mode" => "app", "classe" => grade, "age_cible" => AGES.fetch(grade), "events" => [] }
      end

      def self.call(request)
        raise Invalid, "Format de requête invalide" unless request.is_a?(Hash) && request["version"] == VERSION
        item = authorized!(request["exercise_code"])
        new(item, request).response
      rescue Invalid => e
        { "etat" => "bloque", "motif" => e.message }
      rescue StudyFlow::Stale, KeyError, ArgumentError, TypeError
        { "etat" => "bloque", "motif" => "Événement invalide ou périmé" }
      rescue AdaptiveSupport::Unavailable, ReviewEvidence::Invalid, Sources::Unavailable
        { "etat" => "bloque", "motif" => "Autorisation ou support indisponible" }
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
        state = @response.fetch("etat")
        @response = case [state, event["type"]]
        when %w[eleve geste]
          allowed!(event, %w[type action valeurs])
          support.act!(event["action"], values: event.fetch("valeurs"))
          pupil_state
        when %w[eleve soumission]
          submit(event)
        when %w[decision_support decision_support]
          decide(event)
        when %w[tuteur tuteur]
          speak(event)
        else
          raise Invalid, "Événement hors phase"
        end
        @prefix.fetch("events") << event
        @response
      end

      private

      def validate_request!
        allowed!(@request, %w[version exercise_code revision mode classe age_cible events memoire_enfant])
        raise Invalid, "Version ou révision incompatible" unless @request["version"] == VERSION &&
          @request["exercise_code"] == exercise.code && @request["revision"] == exercise.revision
        raise Invalid, "Liste d’événements invalide" unless @request["events"].is_a?(Array)
        grade = @request.fetch("classe")
        raise Invalid, "Classe ou âge invalide" unless AGES.key?(grade) && @request["age_cible"] == AGES[grade]
        memory = @request["memoire_enfant"]
        raise Invalid, "Mode inconnu" unless %w[app app_memory].include?(@request["mode"])
        if @request.key?("memoire_enfant")
          raise Invalid, "Mémoire hors contrat" unless @request["mode"] == "app_memory" && memory.is_a?(Hash) && memory.present?
          validate_memory!(memory)
        end
        level = exercise.curriculum_unit.grade_level.code
        path = memory&.dig("contexte_parcours_harness")
        return if grade == level && !path
        raise Invalid, "Parcours incompatible" unless path && path["type_activite"] == "revision_prerequis" &&
          path["classe_eleve"] == grade && path["niveau_activite"] == level && AGES.keys.index(grade) > AGES.keys.index(level)
      end

      def validate_memory!(memory)
        banned = TrainingPolicy.exclusions.to_a + TrainingPolicy.proposal.fetch("memory_probe").keys
        memory.each do |name, values|
          permitted = MEMORY_FIELDS.fetch(name)
          if %w[methodes_observees observations_anterieures].include?(name)
            raise Invalid, "Liste mémoire invalide" unless values.is_a?(Array)
          else
            values = [values]
          end
          raise Invalid, "Liste mémoire vide" if values.empty?
          values.each do |entry|
            raise Invalid, "Donnée mémoire invalide" unless entry.is_a?(Hash) && entry.present? && (entry.keys - permitted).empty? &&
              entry.values.all? { |v| v.is_a?(String) && v.present? }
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
        { "etat" => "eleve", "ecran" => screen.pupil(submission), "alerte" => alert }.compact
      end

      def submit(event)
        allowed!(event, %w[type champs repere gestes])
        raise StudyFlow::Stale if event.key?("gestes") && event["gestes"] != []
        proof = event["repere"]
        if event.key?("repere")
          raise StudyFlow::Stale unless @study.phase == "proof" && PublicScreen::PROOF.key?(proof)
        end
        answer = screen.decode(event.fetch("champs"))
        result = @flow.assess(@task, answer, repere: proof)
        case result.fetch(:status)
        when "manquant", "a_preciser", "estime"
          message = result[:message].presence
          if message.nil? && result[:status] == "a_preciser"
            field = @task.fields.find { |item| result.dig(:fields, item.fetch("id")) == "a_preciser" }
            message = @task.answer_instruction(field) if field
          end
          return pupil_state(message || "Complète ta réponse.")
        when "juste", "incorrect", "partiel"
          @submission = Submission.new(answer, result.fetch(:fields), proof)
        else
          raise Invalid, "Réponse à revoir"
        end
        @facts = TurnContext.new(@study, @task, theme: @theme, support: support).call(
          answer: answer, result: result, repere: proof, mode: @flow.guidance_mode, threshold: @flow.threshold)
        turn = screen.tour(@facts, @request, history)
        return { "etat" => "tuteur", "tour" => turn } unless @facts[:mode_attendu] == "GUIDER" && support.options.any?

        options = support.options
        ref = Meka::Exercise.digest([@prefix, event, turn, options])
        { "etat" => "decision_support", "ref_decision" => ref, "tour" => turn, "options" => options }
      end

      def decide(event)
        allowed!(event, %w[type ref_decision choix])
        raise Invalid, "Décision périmée" unless event["ref_decision"] == response.fetch("ref_decision")
        raise Invalid, "Options modifiées" unless response.fetch("options") == support.options
        choice = event.fetch("choix")
        raise Invalid, "Support non proposé" unless response.fetch("options").any? { |opt| opt["ref"] == choice }
        previous = support.description unless choice == "garder"
        support.choose!(choice)
        { "etat" => "tuteur", "tour" => screen.tour(@facts, @request, history, previous: previous) }
      end

      def speak(event)
        allowed!(event, %w[type texte])
        text = event.fetch("texte")
        raise Invalid, "Voix absente" unless text.is_a?(String) && text.present?
        raise Invalid, "Commande dans la voix" if text.match?(TECHNICAL)
        turn = response.fetch("tour")
        ctx = turn.fetch("contexte_app")
        if (steps = ctx["etapes_visuelles"])
          raise Invalid, "Une phrase est requise par étape" unless text.strip.split(/(?<=[.!?])\s+/).size == steps.size
        end
        @history << { "tour" => history.size + 1, "reponse_eleve" => turn["reponse_eleve"],
          "message_tuteur" => text }.merge(ctx.slice("support_actuel", "gestes_observes", "field_verdicts"))
        if ctx.fetch("mode_attendu") == "GUIDER"
          pupil_state
        else
          { "etat" => "termine", "mode_attendu" => ctx["mode_attendu"] }
        end
      end
    end
  end
end
