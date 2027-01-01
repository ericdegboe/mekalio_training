# frozen_string_literal: true

module Meka
  # Translate only schema keys at the source boundary. Retain the original
  # objects for receipt digests and the old export for historical clients.
  module LegacyVocabulary
    MAP = JSON.parse(Rails.root.join("config/meka/legacy_vocabulary.json").read, freeze: true)
    LEGACY_APPROACHES = MAP.fetch("approaches").transform_values { |key| MAP.fetch("legacy_export").fetch(key) }.freeze

    def self.normalize(scope, source)
      aliases = MAP.fetch(scope)
      source.each_with_object({}) do |(key, value), result|
        canonical = aliases.fetch(key, key)
        raise ArgumentError, "Ambiguous field: #{canonical}" if result.key?(canonical)

        result[canonical] = value
      end
    end
  end
end
