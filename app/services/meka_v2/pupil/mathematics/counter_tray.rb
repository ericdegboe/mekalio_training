# frozen_string_literal: true

module MekaV2
  module Pupil
    module Mathematics
      # Moving a counter only changes its location. The original source slot
      # stays available for a return trip. Choices printed below remain examples.
      class CounterTray < Marks
        attr_reader :last_row

        def initialize(view, history, labels, rows)
          @last_row = rows.size - 1
          @images = rows.flat_map { |row| Array.new(row.count, row.image) }
          super(view, history, labels, mode: :tray, cue: "Touche ou glisse les objets pour les mettre de côté.")
        end

        def movable?(index) = index < @images.size

        def objects
          selected.select { |index| movable?(index) }.to_h { |index| [index, @images[index]] }
        end

        def observations
          selected.map { |index| "#{movable?(index) ? 'À côté' : 'Marque'} · #{@labels.fetch(index)}" }
        end

        private

        def verb(index)
          return super unless movable?(index)

          marked?(index) ? "Remettre en place" : "Mettre de côté"
        end
      end
    end
  end
end
