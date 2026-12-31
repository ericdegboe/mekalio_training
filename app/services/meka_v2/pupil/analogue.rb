module MekaV2
  module Pupil
    module Analogue
      DATA = %w[payload speech_specs template_defaults vision_sheet revision provenance].freeze

      module_function

      def resolve(exercise)
        seed = exercise.template_defaults["analogue_seed"]
        SealedVariant.new(exercise).resolve(seed)
      rescue ArgumentError, KeyError, IndexError, JSON::ParserError, Sources::Unavailable, Enumerable::SoleItemExpectedError => error
        Rails.logger.info("Analogue scellé indisponible · #{exercise.code} · #{error.class}")
        nil
      end
    end
  end
end
