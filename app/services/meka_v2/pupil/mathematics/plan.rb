# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Resolve a new plan for each edition. Slots change the material, not the
      # mathematical problem. The tutor can always keep the present support.
      class Plan
        Material = Catalogue::Material
        GRID = Material.new("direct.data", "paper.grid")
        SHARE = Material.new("direct.data", "bars.share")
        ROWS = Material.new("picture.array", "geometry.rows")
        BARS = Material.new("bars.model", "bars.model")
        # A shared catalogue tag denotes several different ways of comparing.
        # Two empty quantity bars only make sense with quantities to represent.
        COMPARISONS = {
          "tokens.objects" => [:bar_model, BARS],
          "tokens.bundles" => [:bar_model, BARS],
          "place.digits" => [:bar_model, BARS],
          "direct.story" => [:bar_model, BARS],
          "calendar.week" => [:week_cycle, Material.new("calendar.cycle", "calendar.mark")],
          "ribbons.length" => [:units, Material.new("ribbons.units", "ribbons.mark")],
          "cards.pattern" => [:pattern, Material.new("cards.pattern", "cards.pattern")],
          "solid.diagram" => [:profile, Material.new("solid.diagram", "geometry.mark")]
        }.freeze
        PICTURE = Material.new("picture.collection", "picture.mark")
        WHEEL = Material.new("chart.wheel", "chart.wheel")
        INVOICE = Material.new("table.invoice", "paper.grid")
        DAYS = Material.new("axis.days", "axis.mark")
        OPEN_BUNDLE = Material.new("tokens.bundles", "tokens.untie")
        PARTITION = Material.new("bars.share", "bars.share")

        attr_reader :stock, :materials

        def initialize(task, targets)
          @task = task
          @recipe = Catalogue.for(task.exercise)
          @stock = Stock.new(task, @recipe.collection) if @recipe.collection
          @materials = { base: first_material }
          offer_help(targets)
        end

        def [](view) = materials.fetch(view)
        def paper? = materials.values.any?(&:paper?)
        def alternate_views = materials.keys - [:base]

        private

        def first_material
          initial = @recipe.initial
          return WHEEL if initial.display == "picture.bag" && scene.match?(/\broue\b/i)
          return INVOICE if initial == GRID && invoice?
          return initial unless stock && initial.display.start_with?("tokens.")
          return ROWS if stock.array? && (stock.long? || stock.dense?)
          return GRID if stock.dense?

          initial
        end

        def scene = @task.steps.first.fetch("scene", "")

        def invoice?
          @task.exercise.template_payload["family"] == "budget_pay" &&
            [scene, @task.steps.first["prompt"]].join(" ").match?(/\b(tableau|facture|relevé|ticket|tarifs)\b/i)
        end

        def offer_help(targets)
          add(:concrete, concrete) if targets.include?("concrete")
          offer_comparison if targets.include?("bar_model")
          add(:pictorial, PICTURE) if stock && targets.include?("pictorial")
          add(:strip, DAYS) if self[:base].display == "calendar.month"
          add(:partition, PARTITION) if shareable?
          if self[:base].pencil == "place.digits" && concrete&.display == "tokens.bundles"
            add(:bar_model, BARS)
            add(:untie, OPEN_BUNDLE)
          end
        end

        # Otherwise the active material already has the relevant action
        # (e.g. a scale, a route, or marking a row). Keep it in place.
        def offer_comparison
          option = COMPARISONS[self[:base].display]
          return unless option
          return if option.first == :profile && @task.exercise.template_payload["family"] != "solid_or_flat"

          add(*option)
        end

        # Both representations need the same small set of distributable objects.
        def shareable?
          self[:base].pencil == "tokens.share" && stock.kind == "share" &&
            @task.exercise.template_payload["family"] == "exact_part" && stock.groups.between?(2, 3)
        end

        def concrete
          if stock&.dense?
            return ROWS if stock.array? && @recipe.concrete&.display == "tokens.groups"
            return SHARE if !stock.array? && (@recipe.concrete || @recipe.initial.display.start_with?("tokens."))
          end
          @recipe.concrete
        end

        def add(key, value)
          materials[key] = value if value && !materials.value?(value)
        end
      end
    end
  end
end
