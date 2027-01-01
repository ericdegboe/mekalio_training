# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # An oblique drawing with a named front face ABCD and rear face EFGH.
      # Surface, edge and vertex highlights all use the same eight coordinates.
      class BoxSketch < Sketch
        FACES = { "F" => "ABCD", "B" => "EFGH", "R" => "BCGF", "L" => "ADHE",
                  "T" => "ABFE", "D" => "DCGH" }.freeze
        EDGES = %w[AB BC CD DA EF FG GH HE AE BF CG DH].freeze
        attr_reader :vertices

        def initialize(length, rise, depth, turn: 0)
          length, depth = depth, length if turn.odd?
          dx = depth * 0.46
          dy = depth * 0.36
          super(length + dx, rise + dy)
          box = [[0, dy], [length, dy], [length, height], [0, height]]
          front = %w[A B F E].rotate(turn)
          bottom = %w[D C G H].rotate(turn)
          labels = [front[0], front[1], bottom[1], bottom[0], front[3], front[2], bottom[2], bottom[3]]
          @vertices = labels.zip(box + box.map { |x, y| [x + dx, y - dy] }).to_h
          @rear = labels.last
          skin = [labels.first(4), labels.values_at(1, 2, 6, 5), labels.values_at(0, 1, 5, 4)]
          skin.each { |face| polygon(vertices.values_at(*face)) }
          EDGES.each { |line| edge(line, line.include?(@rear) ? "stroke dash" : "stroke") }
        end

        def points(letters) = letters.chars.map { |l| vertices.fetch(l) }
        def edge(ends, style = "accent") = line(*points(ends).flatten, style)
        def face(letters) = polygon(points(letters), "paint")
        def corner(letter) = circle(*vertices.fetch(letter), 0.2 * size, "paint")

        def mark(letters, label)
          point = points(letters).transpose.map { |v| v.sum.fdiv(v.size) }
          target(*point, label)
        end
      end
    end
  end
end
