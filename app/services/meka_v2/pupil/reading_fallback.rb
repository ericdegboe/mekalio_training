# frozen_string_literal: true

require "open3"

module MekaV2
  module Pupil
    # For the small subset of CI drawings without an exact library image.
    # Keep the same coordinates and primitive validation with or without JS.
    module ReadingFallback
      module_function

      def images(material)
        return [] unless material["subject"] == "READ"

        if material.key?("paths")
          data = material.slice("style", "paths")
        else
          data = material.slice("bank", "tiles")
          bank = VariableBank.find_by(subject: "READ", kind: "visual_atlas", active: true, code: data.fetch("bank"))
          return [] unless bank
        end

        ReaderBoard::CACHE.fetch([:reading_fallback, bank&.cache_key_with_version, Meka::Exercise.digest(data)], skip_nil: true) do
          input = { material: data, atlas: bank&.entries&.slice("drawing", "atlas") }
          result, _, status = Open3.capture3("node", Rails.root.join("script/eleve_reading.mjs").to_s, stdin_data: input.to_json)
          next unless status.success?

          JSON.parse(result).map { |svg| ReadOnlySvg.image(ReadOnlySvg.document(svg).root) }
        end || []
      rescue Errno::ENOENT, JSON::ParserError, Nokogiri::XML::SyntaxError
        []
      end
    end
  end
end
