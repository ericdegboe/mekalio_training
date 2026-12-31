# frozen_string_literal: true

module MekaV2
  module Pupil
    # The same public coordinates describe each individual lesson example,
    # exercise and retry. Never borrow the layout from another edition.
    module ReadingFigure
      module_function

      def workshop_table(parameters)
        cells = 4.times.map { |i| 4.times.map { |j| parameters.fetch("cell_#{i}_#{j}") } }
        { "type" => "tableau", "title" => parameters.fetch("table_title"), "columns" => cells.first,
          "rows" => cells.drop(1), "row_headers" => true }
      end

      def build(code, p)
        case code
        when "R-CE1-T04"
          bowls = %w[a b c d].map do |id|
            path = p.fetch("path_#{id}")
            points = path.scan(/M(\d+) (\d+)a9 12 28 1 0 18 0a9 12 28 1 0 -18 0Z/)
            return unless points.any? && points.size == path.count("M")

            { name: "Bol #{id.upcase}", grains: points.map { |x, y| [x.to_i + 9, y.to_i] } }
          end
          { kind: :bowls, bowls: bowls, legend: p.fetch("legend") }
        when "R-CE2-T03"
          { kind: :maps, maps: [{ top: p.fetch("top_edge"), bottom: p.fetch("bottom_edge"),
            cells: ordered_labels(p, %w[a b c d]) }], legend: p.fetch("legend") }
        when "R-CM1-C10"
          maps = 4.times.map do |i|
            { top: p.fetch("map_#{i}"), bottom: p.fetch("entry"),
              cells: ordered_labels(p, 4.times.map { |j| "#{i}_#{j}" }) }
          end
          { kind: :maps, maps: maps, facing: p.fetch("facing") }
        when "R-CM1-T05", "R-CM1-T09"
          motifs(p, columns: code == "R-CM1-T05" ? 3 : 2)
        when "R-CM1-T04", "R-CM2-T03"
          itinerary(p, tour: code == "R-CM2-T03")
        end
      end

      # SVG text order loses positions, arrow directions and unlabelled
      # objects. Describe all alternatives alike and leave counting to the pupil.
      def transcript(figure)
        parts = case figure.fetch(:kind)
        when :bowls
          figure.fetch(:bowls).map { |bowl| bowl_label(bowl) }
        when :maps
          figure.fetch(:maps).map do |map|
            [map[:top], figure[:facing], grid_label(map[:cells], 2), map[:bottom]].compact.join(". ")
          end
        when :motifs
          figure.fetch(:frames).map do |frame|
            labels = frame[:cells].map { |cell| cell ? cell[:label] : "case vide" }
            [frame[:title], grid_label(labels, figure[:columns])].join(". ")
          end
        when :itinerary
          [figure[:title], *figure[:nodes].map { |node| "#{node[:title]} · #{node[:label]}" }, *figure[:arrows].pluck(:label)]
        end
        [*parts, figure[:legend]].compact_blank.join(". ")
      end

      def bowl_label(bowl)
        [bowl[:name], *bowl[:grains].map { "graine" }].join(" · ")
      end

      def grid_label(labels, columns)
        labels.each_slice(columns).zip(["En haut", "En bas"]).map do |row, position|
          "#{position}, de gauche à droite · #{row.join(' · ')}"
        end.join(". ")
      end

      def ordered_labels(p, keys)
        keys.sort_by do |key|
          x, y = p.fetch("path_#{key}").match(/\AM(\d+) (\d+)H/).captures.map(&:to_i)
          [y, x]
        end.map { |key| p.fetch("label_#{key}") }
      end

      def motifs(p, columns:)
        frames = (p["frame_1"] ? 2 : 1).times.map do |i|
          cells = Array.new(columns * 2)
          4.times do |j|
            path, x, y = p.fetch_values("path_#{i}_#{j}", "x_#{i}_#{j}", "y_#{i}_#{j}")
            # Preserve the two empty positions on a six-place model.
            xs = if columns == 3 then [52, 184, 316]
            elsif p["frame_1"] then i.zero? ? [28, 124] : [244, 340]
            else [97, 271]
            end
            row, col = [48, 136].index(y.to_i), xs.index(x.to_i)
            return unless row && col && !cells[row * columns + col]

            asset = ReadingSatin::MOTIFS.find { |prefix, _| path.start_with?(prefix) }&.last
            return unless asset

            label = { "voilier-lecture" => "bateau", "coeur-lecture" => "cœur", "etoile" => "étoile" }.fetch(asset, asset)
            cells[row * columns + col] = { asset: asset, label: label }
          end
          { title: p.fetch("frame_#{i}", p.fetch("figure_title")), cells: cells }
        end
        { kind: :motifs, frames: frames, columns: columns }
      end

      def itinerary(p, tour:)
        xs, ys = tour ? [[82, 328], [44, 182]] : [[84, 332], [48, 197]]
        nodes = [0, 1, 3, 2].map.with_index do |corner, i|
          { x: xs[corner % 2], y: ys[corner / 2], title: p.fetch("#{tour ? 'name' : 'node'}_#{i}"), label: p.fetch("label_#{i}") }
        end
        arrows = p.keys.grep(/\Apath_\d+\z/).sort.map do |key|
          path = p.fetch(key)
          # The CM1 paths already contain the tips. For the CM2 itinerary
          # draw an arrowhead at L, never at M, including upward journeys.
          segment = path.split(" M").first
          coords = segment.scan(/\d+/).map(&:to_i)
          x, y, a, b = coords
          tx = segment.include?("V") ? x : a
          ty = segment.include?("H") ? y : b || a
          closest = ->(cx, cy) { nodes.min_by { |n| (n[:x] - cx)**2 + (n[:y] - cy)**2 } }
          from, to = closest.call(x, y), closest.call(tx, ty)
          { path: path, label: "#{from[:title]} vers #{to[:title]}" }
        end
        { kind: :itinerary, view_box: p.fetch("view_box"), nodes: nodes, width: tour ? 154 : 160,
          title: p["diagram_title"], arrows: arrows, tips: tour, legend: p.fetch("legend") }
      end
    end
  end
end
