# frozen_string_literal: true

module MekaV2
  module Pupil
    module Illustrations
      # Layers are ordered back to front. Strings refer to the satin library,
      # symbols to local illustrations. Neither contains an answer.
      module Drawing
        Layer = Data.define(:key, :box, :effect)
        Frame = Data.define(:layers, :width, :height)
        LOCAL_ASSETS = Rails.root.join("app/assets/images/pupil/illustrations").glob("*.{png,svg}").to_h do |file|
          [file.basename(".*").to_s.tr("-", "_").to_sym, "pupil/illustrations/#{file.basename}"]
        end.freeze

        # Baseline in the library's square cutouts, normalized to 160 units.
        BASELINES = { "bol" => 113, "banane" => 122, "cahier" => 124, "velo" => 126,
          "sac" => 143, "boit" => 149, "mange" => 148, "court" => 153, "dort-natte" => 107 }.freeze

        def self.available?(key)
          return false if key.blank?
          return LOCAL_ASSETS.key?(key) if key.is_a?(Symbol)

          library = SatinLibrary.open
          entry = library.asset(key)
          entry && library.file(entry).file?
        end

        def self.local_path(key) = LOCAL_ASSETS.fetch(key)

        private

        def layer(key, x = 0, y = 0, width = 160, height = 160, effect: nil)
          Layer.new(key, [x, y, width, height], effect)
        end

        def grounded(key, x, baseline, size)
          top = baseline - (size * BASELINES.fetch(key, 138) / 160.0).round
          layer(key, x, top, size, size)
        end

        def frame(*parts, width: 160, height: 160)
          return if parts.empty? || parts.any? { |part| !part || !Drawing.available?(part.key) }

          Frame.new(parts, width, height)
        end

        def single(key) = frame(layer(key))
      end
    end
  end
end
