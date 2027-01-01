# frozen_string_literal: true

module MekaV2
  module Pupil
    # Build once so the text tutor and the child receive the same directions.
    class TaskStatement
      attr_reader :math

      def initialize(task, material)
        @task = task
        @material = material
        @math = Mathematics::Directions.new(task) if task.exercise.curriculum_unit.subject == "MATH"
      end

      def steps
        @task.exercise.payload.fetch("steps").map do |step|
          text = step.slice("scene", "prompt").transform_values { |value| @task.visible_text(value) }
          text["prompt"] = PrintedDirections.choice(text["prompt"]) if text["prompt"]
          if @task.estimation
            @task.estimation.statement(text)
          elsif @task.reading?
            reading_step(text)
          elsif math
            math_step(text)
          else
            text
          end
        end
      end

      private

      def math_step(text)
        scene = math.scene(text["scene"])
        text["scene"] = scene if scene
        text["prompt"] = math.prompt(text["prompt"]) if text["prompt"].present?
        text
      end

      def reading_step(text)
        heading = @material.result_heading
        text["scene"] = heading if heading
        text.delete("scene") if text["scene"].to_s.squish.match?(/\AÀ toi\.?\z/)
        text["prompt"] = reading_prompt(text["prompt"]) if text["prompt"].present?
        text
      end

      def reading_prompt(prompt)
        if @task.numbered_reading?
          return case_direction if @task.letter_cases?

          return prompt.sub(/\ATouche /, "Repère ").sub("les deux cartes qui montrent ce mot", "les deux écritures de ce mot")
            .sub("ce mot sur deux cartes", "les deux écritures de ce mot")
        end
        choices = @task.fields
        return prompt.sub(/\ARelie /, "Associe ") if choices.many? && choices.all? { |field| field["type"] == "choix" }

        prompt
      end

      def case_direction
        @task.fields.first["type"] == "choix" ? "Choisis la case de la lettre qui va avec ce son." :
          "Coche les cases des lettres qui vont avec ce son."
      end
    end
  end
end
