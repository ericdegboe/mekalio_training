# frozen_string_literal: true

module MekaV2
  module Pupil
    # Notebook pages use one response form, one place for feedback and an
    # optional draft. The catalogue and grader remain the source of truth.
    class NotebookPage
      TEMPLATE = [].freeze
      UNIT_ARTWORK = {}.freeze
      RETRY = "La réponse n’est pas encore juste."
      INSTRUCTION_VERBS = %w[
        Associe Calcule Cherche Choisis Coche Compare Complète Compte Continue Donne
        Écoute Écris Essaie Indique Lis Montre Observe Pose Prends Range Regarde
        Regroupe Relie Relis Répare Repère Retrouve Suis Trouve Vérifie
      ].freeze

      def initialize(task)
        @task = task
      end

      def alternatives(view, _study) = self.class::VIEWS.except(view)
      def controls(_support) = []
      def workspace(_view, _moves) = nil
      def draft_class = nil
      def fields = @task.fields

      # The catalogue title still identifies the edition in navigation. On
      # the desk, prefer an instruction and print each sentence only once.
      def heading = title
      def context_line = (scene.presence unless scene == heading || scene.to_s.match?(/\AÀ toi\.?\z/))
      def question_line = (question.presence unless question == heading)

      def answer_unit = fields.first["unit"]
      def same_answer?(previous, answer) = previous == answer
      def missing_message = "Choisis une réponse à chaque question."
      def duplicate_message = "Tu as déjà essayé ces réponses. Change un choix pour réessayer."

      private

      def short_instruction?(text)
        return false unless text.to_s.match?(/\A[^.!?]{1,60}\.?\z/)

        INSTRUCTION_VERBS.include?(text.split(" ", 2).first)
      end

      def of_name(name)
        name.match?(/\A(?:[aeiouhàâäéèêëîïôöùûü]|y(?![aeiouàâäéèêëîïôöùûü]))/i) ? "d’#{name}" : "de #{name}"
      end
    end
  end
end
