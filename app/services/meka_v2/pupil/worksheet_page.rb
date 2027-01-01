# frozen_string_literal: true

module MekaV2
  module Pupil
    # A public statement is built from the submitted edition, never from
    # reference values or a worked lesson. The answer remains in the form.
    class WorksheetPage < NotebookPage
      include InteractivePage

      attr_reader :task

      def template = @task.exercise.template_payload.fetch("family")
      def scene = @task.steps.pluck("scene").compact_blank.uniq.join(" ")
      def question = @task.steps.pluck("prompt").compact_blank.uniq.join(" ")
      def statement = [heading, context_line, question_line].compact_blank.uniq.join("\n")
      def demonstration(support) = WorksheetExample.new(support)
      def demonstration_description = "Démonstration de l’exercice."
      def targets = guidance.targets
      def guidance = @guidance ||= WorksheetGuidance.new(@task.exercise)
      def duplicate_message = "Tu as déjà essayé cette réponse. Change ta réponse ou ton brouillon."
      def missing_message = "Complète ta réponse."
      def transmission = guidance.transmission
      def hint(verdicts, attempt, view: :base) = guidance.hint(verdicts, attempt, support: presentation(view))
      def paper? = false

      def same_answer?(previous, answer)
        fields.all? do |field|
          left = previous[field["id"]]
          right = answer[field["id"]]
          field["type"] == "selection_multiple" ? Array(left).sort == Array(right).sort : left == right
        end
      end
    end
  end
end
