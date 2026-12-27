module MekaV2
  # Public input for the catalogue's native renderers. Choose the tool from
  # the lesson, and always take the current support from the resolved task.
  # Do not ship templates, private steps, corrections or speech transcripts.
  module VisualMaterial
    # The CT renderer also builds text-only case files. Keep their source tables
    # readable. The rendering test checks this split against every native board.
    CT_DOSSIER_FAMILIES = %w[
      access document opinion match worlds chain discriminate factor links accounts enough rethink after
    ].freeze

    module_function

    def illustrated_exercises
      Exercise.where(template_engine: "math_declarative")
        .or(Exercise.where(template_engine: "ct_context").where("template_payload->>'family' NOT IN (?)", CT_DOSSIER_FAMILIES))
        .or(Exercise.where(template_engine: "read_material").where(
          "vision_sheet IS NOT NULL OR payload #> '{steps,0,data,parameters}' @> ?", [{ id: "view_box" }].to_json
        ))
        .or(Exercise.where("provenance ? 'sealed_reader_route' OR provenance ? 'blind_id'").where(
          "template_engine IN (?)", %w[ct_context read_material]
        )).where(role: "LEARNING")
    end

    def illustrated_units
      Curriculum.active.where(id: illustrated_exercises.select(:curriculum_unit_id))
        .order(Arel.sql(Curriculum::ORDER)).preload(:grade_level)
    end

    def illustrated_ct?(exercise)
      exercise.template_engine == "ct_context" &&
        !CT_DOSSIER_FAMILIES.include?(exercise.template_payload.fetch("family"))
    end

    def pilot?(exercise)
      exercise.template_engine == "ct_context" && Sources::CT_UNITS.include?(exercise.curriculum_unit&.code)
    end

    def illustrated_math?(exercise)
      exercise.template_engine == "math_declarative" && exercise.lesson.autonomy_contract.dig("support_layout", "illustrated_ci").present?
    end

    def board(exercise, task: false)
      return if SealedReader.exercise_route(exercise)

      support = exercise.payload.dig("source", "support")
      family = exercise.template_payload.fetch("family")
      case exercise.template_engine
      when "ct_context"
        material = { "subject" => "CT", "family" => family, "support" => support }
        if task && pilot?(exercise)
          step = exercise.payload.fetch("steps").sole
          material["task"] = { "situation" => step.fetch("scene"), "instruction" => step.fetch("prompt"),
            "fields" => exercise.payload.fetch("interaction").fetch("fields").map { |f| f.slice("id", "label", "type", "options") } }
        end
        material
      when "math_declarative"
        autonomy = exercise.lesson.autonomy_contract.slice("messages", "support_layout", "tools", "task_tools")
        if illustrated_math?(exercise)
          autonomy["interaction"] = exercise.lesson.autonomy_contract.fetch("interaction").slice("choice_icons", "keypad", "single_digit_fields")
        end
        tool = autonomy.fetch("task_tools").fetch(family)
        step = exercise.payload.fetch("steps").first
        fields = exercise.payload.fetch("interaction").fetch("fields").map do |field|
          field.slice("id", "label", "type", "unit", "required", "options")
        end
        view = step.slice("scene", "prompt").merge("support" => support, "fields" => fields,
          "tool" => tool, "orientation" => orientation(tool, step, support), "role" => "reference")
        { "subject" => "MATH", "family" => family, "view" => view, "autonomy" => autonomy,
          "unitCode" => exercise.payload["unit"], "exerciseCode" => exercise.code,
          "bbox" => support && sheet_bounds(exercise, support) }
      end
    end

    def collection?(exercise)
      exercise.template_engine == "math_declarative" &&
        exercise.lesson.autonomy_contract.dig("support_layout", "illustrations").present?
    end

    def course(lesson, role, index = nil)
      autonomy = lesson.autonomy_contract
      cards = autonomy["course_cards"]
      return unless cards.is_a?(Hash)

      rows = cards[role]
      return if rows.blank?
      card = index.nil? ? rows : rows.fetch(index)
      if Sources::CT_UNITS.include?(autonomy["unit_id"])
        return { "subject" => "CT", "family" => card.fetch("kind"), "support" => card.slice("title", "columns", "rows") }
      end
      { "subject" => "MATH", "family" => card.fetch("kind"), "role" => role, "courseCard" => card,
        "autonomy" => autonomy.slice("messages", "support_layout", "tools", "task_tools") }
    end

    def reading(sheet, field)
      { "subject" => "READ", "bank" => sheet.fetch("rendering_bank"),
        "tiles" => sheet.fetch("scenes").fetch(field.fetch("id")) }
    end

    def reading_paths(params, field: nil, row: nil)
      paths = if field
        field.fetch("options").each_index.map do |i|
          params.fetch(params["baseline"] ? "ink_#{field.fetch('id')}_#{i + 1}" : "path_#{row}_#{i + 1}")
        end
      elsif params["ink_sample"]
        [params.fetch("ink_sample")]
      else
        params.fetch_values("ink_one", "ink_two")
      end
      style = params.slice("view_box", "baseline", "lowercase_top", "stroke_width", "linecap", "linejoin", "fill", "stroke")
      { "subject" => "READ", "style" => style, "paths" => paths }
    end

    def sheet_bounds(exercise, support)
      blocks = exercise.vision_sheet.flat_map { |sheet| sheet.fetch("blocks") }
      blocks.find { |b| b["support_id"] == support.fetch("id") && %w[figure table].include?(b["kind"]) }.fetch("bbox")
    end

    # Rank specifies the starting edge, a number track the destination.
    def orientation(tool, step, support)
      return step.fetch("prompt").include?("petit") ? "ascending" : "descending" if tool == "order_track"
      label = case tool
      when "path" then step.fetch("scene")
      when "unit_track", "jump_track", "step_track" then support.fetch("title")
      else return ""
      end
      { "gauche" => "left", "droite" => "right" }.fetch(label.scan(/\b(?:gauche|droite)\b/).last)
    end
  end
end
