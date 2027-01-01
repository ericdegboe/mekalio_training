# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Each whole starts intact. A child can try an unrelated denominator,
      # pick any pieces, then line up two samples without revealing an answer.
      class CuttingDesk < Instrument
        DIVISIONS = 10
        SCALE = 20
        attr_reader :samples

        class Sample
          attr_reader :name, :parts, :ink, :position

          def initialize(name)
            @name = name
            cut(1)
          end

          def cut(parts)
            @parts, @ink, @position = parts, [], 0
          end

          def toggle(piece)
            ink << piece unless ink.delete(piece)
            @position = (SCALE * ink.first).div(parts) if movable?
          end

          def movable? = ink.one?
          def limit = (SCALE * (parts - 1)).div(parts)
          def slide(stop) = @position = stop
          def fraction = 100.0 / parts
          def offset = 100.0 * position / SCALE
        end

        def initialize(view, history, strips)
          @samples = strips.map { |strip| Sample.new(strip.name) }
          super(view, history, cue: "Touche un ruban pour le partager, puis choisis une part.")
        end

        def buttons = @buttons ||= commands.map(&:last)

        def index(row, action, n = nil)
          commands.index { |r, type, value, _| r == row && type == action && value == n }
        end

        def observations
          samples.filter_map do |strip|
            next if strip.parts == 1

            caption = ["Ruban #{strip.name} · #{strip.parts} parts"]
            caption << "marques sur #{strip.ink.map(&:succ).join(', ')}" if strip.ink.any?
            caption << "bord à #{strip.position}/#{SCALE}" if strip.movable?
            caption.join(" · ")
          end
        end

        private

        def commands
          @commands ||= samples.flat_map.with_index { |strip, row| commands_for(strip.name, row) } +
            [[0, :align, nil, "Aligner les parts"]]
        end

        def commands_for(name, row)
          cuts = (1..DIVISIONS).map do |count|
            label = count == 1 ? "Ruban entier" : "Découper en #{count} parts"
            [row, :cut, count, "#{name} · #{label}"]
          end
          marks = DIVISIONS.times.map { |n| [row, :mark, n, "#{name} · Toucher la part #{n + 1}"] }
          moves = SCALE.times.map { |n| [row, :move, n, "#{name} · Déplacer la part au repère #{n}"] }
          cuts + marks + moves
        end

        def enabled?(index)
          row, action, n = commands.fetch(index)
          strip = samples.fetch(row)
          case action
          when :cut then n != strip.parts
          when :mark then strip.parts > 1 && n < strip.parts
          when :move then strip.movable? && n <= strip.limit && n != strip.position
          when :align then samples.select(&:movable?).map(&:position).uniq.many?
          end
        end

        def move(index)
          row, action, n = commands.fetch(index)
          strip = samples.fetch(row)
          case action
          when :cut then strip.cut(n)
          when :mark then strip.toggle(n)
          when :move then strip.slide(n)
          when :align then samples.select(&:movable?).each { |item| item.slide(0) }
          end
        end
      end
    end
  end
end
