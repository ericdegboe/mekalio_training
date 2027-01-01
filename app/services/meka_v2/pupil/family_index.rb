# frozen_string_literal: true

module MekaV2
  module Pupil
    # Reverse a registry once at load time. An ambiguous name must fail
    # at boot instead of silently picking the last renderer in a Hash.
    module FamilyIndex
      def self.build(groups)
        groups.each_with_object({}) do |(handler, names), index|
          Array(names).each do |name|
            raise ArgumentError, "Duplicate presentation #{name.inspect}" if index.key?(name)

            index[name] = handler
          end
        end.freeze
      end
    end
  end
end
