# frozen_string_literal: true

module MekaV2
  module Pupil
    # The course and its examples have their own data. An exercise in the
    # same family is never a substitute for the example's illustration.
    class GuidedExample
      CI_ROLES = {
        "sort_colors" => %w[by_color by_size], "sort_shapes" => %w[by_shape by_color],
        "cross_cell" => %w[place], "cross_check" => %w[fits],
        "relative_fixed" => %w[near_bench], "relative_side" => %w[body_side]
      }.freeze
      CI = %w[M-CI-G01 M-CI-G02 M-CI-G03].freeze
      DIAGRAMS = %w[M-CP2-C06 M-CP2-C09 M-CP2-C10 M-CE1-C06 M-CE2-G02 M-CE2-G03 M-CM2-G09 M-CM2-G16].freeze
      TABLES = %w[M-CE1-C02 M-CE1-C10 M-CE1-P05 M-CE2-N01 M-CE2-N08 M-CE2-P08 M-CM1-C01 M-CM1-P06 M-CM1-P07 M-CM2-N04].freeze
      DOSSIERS = %w[CT-CM1-A01 CT-CM1-A03 CT-CM1-A04].freeze

      def initialize(lesson, theme:)
        @lesson = lesson
        @code = lesson.curriculum_unit.code
        @theme = theme
        @contract = lesson.autonomy_contract
        @native = @contract.fetch("native_course", {})
      end

      def count
        return @contract["lesson_cards"].count { |card| card["slot"] == "example" } if reading?

        case @code
        when *CI then @lesson.worked_examples.size
        when *DOSSIERS, *DIAGRAMS, *TABLES then @native.fetch("examples").size
        else 0
        end
      end

      def fetch(index)
        return unless (0...count).cover?(index)
        return ReadingExample.new(@lesson, index).project(theme: @theme) if reading?
        return ci_geometry(index) if CI.include?(@code)

        example = @native.fetch("examples").fetch(index)
        return dossier(example) if DOSSIERS.include?(@code)

        math(example, index)
      end

      private

      def reading?
        @lesson.curriculum_unit.subject == "READ" && @contract["lesson_cards"].is_a?(Array)
      end

      def ci_geometry(index)
        review = Sources.json(Sources.units("MATH").join(@code, "review.json"))
        return unless review["unit_id"] == @code

        card = review.fetch("examples").fetch(index)
        worked = @lesson.worked_examples.fetch(index)
        kind = card.fetch("kind")
        return unless card["question"] == worked["problem"] && CI_ROLES.key?(kind)

        autonomy = @contract.slice("messages", "support_layout", "tools", "task_tools")
        support = card.slice("title", "columns", "rows").merge("type" => "tableau")
        view = { "prompt" => card["question"], "support" => support, "tool" => autonomy["task_tools"].fetch(kind),
          "fields" => CI_ROLES.fetch(kind).map { |role| { "id" => role } } }
        material = { "subject" => "MATH", "family" => kind, "guided" => true,
          "unitCode" => @code, "view" => view, "autonomy" => autonomy }
        worked.merge("scene" => card["title"], "material" => material, "table" => support.except("title"), "fallback" => true)
      rescue Sources::Unavailable
        nil
      end

      def math(example, index)
        view, demo = example.fetch_values("view", "demo")
        table = view.fetch("support")
        result = demo.slice("steps", "answer").merge("scene" => view["scene"], "problem" => view["prompt"], "table" => table)

        if @code == "M-CM2-G16" && index == 1
          result["net"] = prism_net(table.fetch("rows").first)
          result["fallback"] = result["net"].present?
        elsif DIAGRAMS.include?(@code)
          # Example 2 can be level 3, even in the same edition. Compare
          # the full public view, including object names and their order.
          level = @native.fetch("levels").index { |candidate| candidate["view"] == view }
          if level
            result["board"] = ReaderBoard.example(@lesson, level, theme: @theme)
            result["fallback"] = @code != "M-CM2-G16"
          end
        end

        case @code
        when "M-CP2-C09", "M-CP2-C10"
          result["rule"] = "Un tour complet, c’est un objet dans chaque panier."
        when "M-CE1-C02"
          if (check = view["fields"].find { |field| field["id"] == "controle" })
            result["rule"] = "La case □ représente le résultat que tu as trouvé."
            result["tokens"] = check.fetch("options")
          end
        when "M-CE2-N08"
          start, step, direction, _, left, right = table.fetch("rows").first
          if step == "1/10" && direction == "droite" && start == left && (right - left).between?(1, 2)
            result["tool"] = { kind: :steps, title: "Le premier trait correspond à zéro pas.",
              start: left, tenths: (right - left) * 10 }
            result["table_without_tool"] = result.delete("table")
          end
        when "M-CE2-P08"
          rows = table["columns"].zip(table["rows"].first, table["units"]).map do |label, value, unit|
            [label, "#{value.to_s.gsub(/(?<=\d)(?=(?:\d{3})+$)/, " ")} #{unit}"]
          end
          result["table"] = table.merge("columns" => ["Donnée", "Valeur"], "units" => [], "rows" => rows)
        when "M-CE2-N01"
          if (field = view["fields"].find { |item| item["selection_count"] == 3 })
            result["problem"] = "Choisis les trois étiquettes dans l’ordre."
            result["tokens"] = field.fetch("options")
          end
        when "M-CM1-C01"
          result["tool"] = LocalTool.calculator if index.zero?
        end
        result
      end

      def prism_net(row)
        ab, bc, ca, height, widths, heights = row
        return unless widths.scan(/\d+/).map(&:to_i) == [ab, bc, ca] &&
          heights.scan(/\d+/).map(&:to_i) == [height] * 3

        # C can be to the left of A (an obtuse angle). Preserve its sign.
        x = (ca**2 + ab**2 - bc**2).fdiv(2 * ab)
        { widths: [ab, bc, ca], height: height, cx: x, cy: Math.sqrt(ca**2 - x**2) }
      end

      def dossier(example)
        board = example.fetch("board")
        table = Evidence.arrange(@code, board.slice("title", "columns", "rows"))
        steps = example.fetch("steps").dup
        # The native demo also summarises answers to two questions which
        # are not being asked. Keep the reasoning and the requested answer.
        choices = board.fetch("fields").map { |f| f.fetch("options") }
        combined = choices.first.product(*choices.drop(1)).find do |words|
          words.map { |s| s.delete_suffix(".") }.join(". ") + "." == steps[-2]
        end
        steps.delete_at(-2) if combined
        takeaway = steps.pop
        limit = steps.pop if @code == "CT-CM1-A03"
        if @code == "CT-CM1-A03" && combined
          steps << combined.take(2).join(" · ")
        end
        example.slice("problem", "answer").merge("scene" => board.fetch("situation"), "table" => table,
          "steps" => steps, "limit" => limit, "takeaway" => takeaway)
      end
    end
  end
end
