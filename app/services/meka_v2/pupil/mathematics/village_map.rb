# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class VillageMap < Diagram
        def description = "Réseau de pistes partant du village #{start}."
        def cue = "Touche les villages pour suivre ton trajet."
        def start = values[4]
        def paths = values.drop(6)

        def build(stage, example)
          plot = Sketch.new(10, 3.8, join: true)
          plot.caption = paths.map.with_index(1) { |path, i| "Trajet #{i} · #{path.split.join(' → ')}" }.join("　").presence
          roads(stage).each { |a, b| plot.line(*points.fetch(a), *points.fetch(b)) }
          trace(plot, example.answers) if stage == 3
          visited = stage > 1 ? accessible : [start]
          points.each do |name, (x, y)|
            plot.circle(x, y, 0.6, visited.include?(name) ? "trace" : "shape")
            plot.text(x, y, name, scale: 1.25)
            plot.target(x, y, "Village #{name}")
          end
          plot
        end

        private

        def points
          @points ||= rows.to_h { |name, x, y, *| [name, [(x - 1) * 2.5, (2 - y) * 3.8]] }
        end

        def roads(stage)
          links = rows.flat_map do |name, _, _, neighbours, *|
            neighbours.split.filter_map { |b| [name, b].sort if points.key?(b) }
          end.uniq
          return links if stage.zero? || values[5] == "aucun"

          action, pair = values[5].split
          change = pair.chars.sort
          action == "ouvrir" ? links | [change] : links - [change]
        end

        def accessible
          vertices = [start]
          edges = roads(2)
          vertices.each do |vertex|
            edges.each { |edge| vertices.concat(edge - vertices) if edge.include?(vertex) }
          end
          vertices
        end

        def trace(plot, answers)
          return unless answers.key?("trajet")

          path = paths.fetch(answers["trajet"].split.last.to_i - 1)
          path.split.each_cons(2) { |a, b| plot.line(*points.fetch(a), *points.fetch(b), "trace") }
        end
      end
    end
  end
end
