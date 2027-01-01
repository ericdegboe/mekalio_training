# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      class StripWork < Instrument
        attr_reader :pieces, :painted, :aligned

        def initialize(view, moves, strips, mode, area: false)
          @strips, @operation = strips, mode
          @area = area
          @pieces = strips.map { |strip| strip.widths.size }
          @painted = strips.map { |strip| strip.coloured.size }
          @aligned = false
          super(view, moves, cue: instructions)
        end

        def buttons
          @buttons ||= commands.map(&:last)
        end

        def alignment_label = @area ? "Rapprocher les carrés" : "Rapprocher les bandes"

        def commands
          @commands ||= begin
            items = @strips.flat_map.with_index do |strip, i|
              labels = []
              labels << [i, :trace, "Marquer #{strip.name}"] if @operation == :trace
              if @operation == :cut
                labels << [i, :split, "Découper #{strip.name} en #{strip.limit} parts"]
              end
              if %i[assemble cut mark].include?(@operation)
                action = @operation == :assemble ? "Ajouter un morceau" : "Colorier une part"
                labels << [i, :ten, "Colorier dix parts · #{strip.name}"] if strip.limit == 100
                labels << [i, :add, "#{action} · #{strip.name}"]
              end
              labels
            end
            items << [0, :align, alignment_label] if alignable?
            items
          end
        end

        def index(row, action)
          commands.index { |i, type, _| row == i && type == action }
        end

        def observations
          data = @strips.each_index.filter_map do |i|
            next if pieces[i] == @strips[i].widths.size && painted[i] == @strips[i].coloured.size

            "#{@strips[i].name} · #{pieces[i]} parts par unité, #{painted[i]} marquées"
          end
          selected.each { |i| data << "Bande marquée · #{@strips[i].name}" }
          data << (@area ? "Carrés rapprochés" : "Bandes rapprochées") if aligned
          data
        end

        private

        def alignable? = @operation == :align || @strips.many? && @operation == :cut

        def instructions
          return "Touche un carré pour le partager, puis colorie les parts." if @area

          case @operation
          when :trace then "Touche une bande pour la marquer."
          when :align then nil # The button already names the only available gesture.
          when :cut then "Touche la bande pour la partager, puis colorie une part."
          when :assemble then "Touche un morceau pour le poser sur la bande."
          else "Touche la bande pour colorier une part."
          end
        end

        def enabled?(index)
          row, action = commands.fetch(index)
          case action
          when :align then !aligned && (@operation == :align || pieces.all? { |n| n > 1 })
          when :trace then true
          when :ten then pieces[row] > 1 && painted[row] + 10 <= pieces[row]
          when :split then pieces[row] == 1
          when :add
            return painted[row] < @strips[row].limit if @operation == :assemble

            pieces[row] > 1 && painted[row] < pieces[row]
          end
        end

        def move(index)
          row, action = commands.fetch(index)
          case action
          when :trace then selected << row unless selected.delete(row)
          when :ten then painted[row] += 10
          when :align then @aligned = true
          when :split then pieces[row] = @strips[row].limit
          when :add then painted[row] += 1
          end
        end
      end
    end
  end
end
