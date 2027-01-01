# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Printed sets are read from the active plate. A proposed result is a
      # separate drawing, never an extra collection of objects to count.
      class Collection < Figure
        Group = Data.define(:label, :count, :image)
        def label = drawing? ? "Voir le dessin" : "Manipuler les objets"
        def drawing? = display == "picture.collection"
        def grid = @grid ||= stock.grid
        def empty_bowl? = page.task.empty_bowl?
        def counting_bowl? = page.task.counting_bowl?

        def description
          return "Un bol vide." if empty_bowl?
          return grid.description if grid

          "Les objets de l’énoncé sont répartis en lots."
        end
        def partial = sharing? ? "distribution" : "collection"
        def lot_count = stock.groups || 2
        def sharing? = pencil == "tokens.share" || %w[fair_split halve_it one_share].include?(template)
        def parts(stage)
          return Array.new(lot_count, 0) if stage.zero?
          return Array.new(lot_count, 1) if stage == 1 && stock.kind == "share"
          return Array.new(lot_count, 0) if stage == 1
          if stock.kind == "split"
            left, right = values.values_at(0, 2)
            return [left || stock.units - right, right || stock.units - left]
          end

          Array.new(lot_count, stock.units / lot_count)
        end
        def frame_groups(lines)
          return yield unless %w[addition removal].include?(stock.kind) && lines.size >= 3

          [lines.take(1), lines[1, 1], lines.drop(2)]
        end

        def frame(stage, example) = CollectionFrame.new(self, stage, example)
        def pairs? = pencil == "tokens.pairs"
        def array? = pencil == "geometry.rows"

        def marks(history)
          return markings(history, ["Bol vide"], cue: "Touche le bol pour le marquer.") if empty_bowl?
          if sharing?
            return Distribution.new(view, history, stock.units, lot_count, shared: page.plan.materials.key?(:partition))
          end

          labels = groups.flat_map do |group|
            next [group.label] if array?
            next ["#{group.label}, vide"] if group.count.zero?

            (1..group.count).map { |n| "#{group.label}, objet #{n}" }
          end
          return CounterTray.new(view, history, labels, tray_rows) if tray_rows.any?

          markings(history, labels, **gesture)
        end

        def images
          return %w[perle-rouge perle-bleue] if template == "bead_total"

          @images ||= begin
            # Containers are useful only in matching problems.
            names = Objects.images([scene, stock&.title, stock&.row, question].compact.join(" "))
            multiple_objects? ? names : names - %w[panier bol]
          end
        end

        def groups
          @groups ||= sizes.map.with_index do |count, index|
            image = images[multiple_objects? ? index : 0] unless drawing?
            Group.new(names[index] || "Lot #{index + 1}", count, image)
          end
        end

        private

        def multiple_objects? = (pairs? && stock.kind == "parallel") || template == "bead_total"

        def tray_rows
          return [] unless pencil == "tokens.objects" && !grid

          case stock.kind
          when "addition" then groups.take(2)
          when "removal" then groups.take(1)
          when "change", "operation", "double", "double_or_half", "triple", "split" then groups
          when "two_sides", "comparison" then groups.none? { |group| group.count.zero? } ? groups : []
          else []
          end
        end

        def gesture
          return { cue: "Touche deux objets pour former une paire.", mode: :pairs, verb: "Apparier" } if pairs?
          return { cue: "Touche une rangée pour la marquer." } if array?
          return { cue: "Touche un objet pour le barrer.", verb: "Barrer" } if stock.taken.positive?

          { cue: "Touche un objet pour le marquer.", mode: :route }
        end

        def sizes
          case stock.kind
          when "parallel", "split", "double", "displacement" then grid_groups
          when "addition", "removal" then stock.grid_counts.drop(2).unshift(*starting_sizes)
          when "two_sides" then sides
          when "operation", "change" then stock.units > values.first ? [values.first, stock.units - values.first] : [values.first]
          when "plates" then stock.row_sizes
          when "comparison" then values.values_at(0, 2)
          when "trays" then Array.new(values.first * (values[2] || 1), values[1])
          when "rows", "dots" then Array.new(values.first, values[1])
          when "double_or_half", "triple" then Array.new(stock.units / values.first, values.first)
          when "basket_story" then values[1] ? Array.new(values.first, values[1]) : [stock.units]
          when "difference" then [values[1], values[5]]
          when "story" then values.first(3).grep(Integer)
          else [stock.units]
          end
        end

        def starting_sizes = stock.kind == "removal" ? [stock.units] : stock.grid_counts.first(2)

        def sides
          return stock.row_sizes unless values.include?(nil) && !values.include?("=")

          left, right = values.slice_before(&:nil?).to_a
          [left.grep(Integer).sum, right.grep(Integer).sum]
        end

        def grid_groups
          case stock.kind
          when "displacement" then [stock.units, stock.grid_counts.drop(1).sum]
          when "double" then template == "make_double" ? [stock.units / 2] * 2 : stock.grid_counts
          when "split" then stock.grid_counts.presence || [stock.units]
          else template == "digit_match" ? [stock.units] : stock.grid_counts
          end
        end

        def proposals
          options = page.fields.first.fetch("options")
          options == %w[Oui Non] ? ["Proposition"] : options
        end

        def names
          return ["Rouges", "Bleues"] if template == "bead_total"

          @names ||= case stock.kind
          when "addition" then ["Au départ", "Avec", *proposals]
          when "removal" then ["Au départ", *proposals]
          when "displacement" then ["Avant", "Après"]
          when "change" then columns
          when "comparison", "two_sides" then ["Gauche", "Droite"]
          when "difference" then [values.first, "Écart"]
          when "parallel", "split"
            return ["Collection"] if template == "digit_match"
            return proposals if template == "digit_pick"

            ["A", "B"]
          when "plates" then columns
          when "rows", "dots", "trays" then []
          else ["A", "B"]
          end
        end
      end
    end
  end
end
