# frozen_string_literal: true

require_relative "input"

module Meka
  # Grades an immutable, server-side task, never a correction supplied by a
  # child. Session transitions and evidence of mastery belong to the caller.
  module Grading
    # Only used by the offline audit to opt its compiled exercises into the
    # same checks. Neither a raw Hash nor a serialized record is gradable.
    module Gradable
    end

    module_function

    def blank_input?(value)
      value.nil? || (value.is_a?(String) && value.match?(/\A[[:space:]]*\z/)) || value == []
    end

    def judge(input, field, control)
      return "bloque" if control["mode"] == "interdit"
      return field["required"] ? "manquant" : "omis" if blank_input?(input)
      return "revue" if control["mode"] == "revue"
      return "bloque" unless control["mode"] == "automatique"

      ref = control.fetch("reference")
      ok = case control["rule"]
           when "formule"
             n, reason = Input.read_number(input, field)
             return "incorrect" if %i[unit reduce].include?(reason) || (reason == :dimension && field["unit_required"])
             return "a_preciser" unless n
             options = field.fetch("options")
             return "a_preciser" if options.any? && options.none? { |option| Input.number(option, field) == n }
             n == Input.number(ref, field)
           when "expression_structuree"
             model, = Input.parse_input(control.fetch("model"))
             return "bloque" unless model
             expected = Input.evaluate(model).first
             expression = Input.expression(input, field, model: model)
             return "a_preciser" unless expression
             expression == expected
           when "date_calendaire"
             date = Input.calendar(input)
             return "a_preciser" unless date
             date == Input.calendar(ref)
           when "choix_unique"
             return "a_preciser" unless input.is_a?(String)
             value = input.strip
             options = field.fetch("options")
             matches = options.select { |x| x == value }
             matches = options.select { |x| x.casecmp?(value) } if matches.empty?
             return "a_preciser" unless matches.one?
             matches.first == ref
           when "pliage_cube"
             return "a_preciser" unless input.is_a?(Array) && input.length == 2 && input.all?(Integer)
             ref.include?(input)
           when "ordre", "selection_multiple", "passage"
             options = field.fetch("options")
             domain = field["indexing"] == "position_zero" ? options.each_index.to_a : options
             return "a_preciser" unless input.is_a?(Array) && input.size <= domain.size
             return "a_preciser" unless input.uniq == input && (input - domain).empty?
             return "a_preciser" if control["rule"] == "ordre" && input.size != domain.size
             return "a_preciser" if control["rule"] == "passage" && input.size != ref.size
             control["rule"] == "selection_multiple" ? input.sort == ref.sort : input == ref
           else
             return "bloque"
           end
      ok ? "juste" : "incorrect"
    end

    def available_cell?(grid, position)
      position.is_a?(Array) && position.size == 2 && position.all?(Integer) &&
        position.first.between?(0, grid.fetch("columns") - 1) &&
        position.last.between?(0, grid.fetch("rows") - 1) &&
        !grid.fetch("squares").include?(position)
    end

    def grade_catalogue(exercise, answer)
      return { status: "bloque" } unless exercise.practice?
      decision = Interaction.new(exercise).grade(answer)
      status = { "correct"=>"juste", "review"=>"revue", "incorrect"=>"incorrect" }.fetch(decision)
      { status: status, fields: { exercise.primary_field.fetch(:id) => status } }
    rescue ArgumentError
      { status: "a_preciser" }
    end

    def grade(exercise, answer)
      return { status: "bloque" } unless exercise.frozen?
      record = if exercise.is_a?(Gradable)
                 exercise
               elsif defined?(Meka::Exercise) && exercise.instance_of?(Meka::Exercise)
                 return grade_catalogue(exercise,answer) if exercise.source[:kind] == "catalogue"
                 exercise.grading_record
               end
      return { status: "bloque" } unless record && record["schema"] == "meka.exercise/2" &&
        %w[a_relire valide].include?(record.dig("source", "review", "status")) &&
        record.dig("source", "internal") == true
      return { status: "bloque" } if record.dig("steps", 0, "data", "prompt_state") == "illisible"

      fields = record.fetch("interaction").fetch("fields")
      controls = record.fetch("correction").fetch("controls").to_h { |c| [c.fetch("field"), c] }
      return { status: "a_preciser" } unless answer.is_a?(Hash) && (answer.keys - controls.keys).empty?

      grid = record.dig("interaction", "grid")
      decisions = fields.to_h do |field|
        key = field.fetch("id")
        control = controls.fetch(key)
        value = answer[key]
        if control["rule"] == "pliage_cube" && !blank_input?(value)
          return { status: "bloque" } unless grid
          next [key, "a_preciser"] unless available_cell?(grid, value)
        end
        [key, judge(value, field, control)]
      end

      results = decisions.values.reject { |decision| decision == "omis" }
      status = %w[bloque a_preciser manquant incorrect revue].find { |decision| results.include?(decision) }
      { status: status || (results.empty? ? "manquant" : "juste"), fields: decisions }
    end
  end
end
