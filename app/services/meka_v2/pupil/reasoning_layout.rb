# frozen_string_literal: true

module MekaV2
  module Pupil
    # A template describes the shape of a source. Grade affects the amount
    # of help offered, never the data or which claim is true.
    class ReasoningLayout
      FAMILIES = {
        scene: %w[belongings change compare detail order predict prediction twin window clarify],
        sort: %w[both odd sort misplaced regroup sorting split],
        pattern: %w[repair rhythm fork growth],
        compare: %w[open rivals series testing verify access document accounts design discriminate echo factor
          fairtest fitness match notice outlier synthesis],
        evidence: %w[apply omit revise either enough exception grounds group minimal question refute remaining
          reply rethink reverse after interest reconsider status],
        links: %w[conflict filter itinerary ledger links nested priority reason association bridge chain worlds],
        table: %w[crossing poll record bounds headline],
        route: %w[route], parcel: %w[origin], legend: %w[legend]
      }.freeze
      BY_FAMILY = FamilyIndex.build(FAMILIES)
      UNASSISTED = %w[apply omit revise clarify both odd sort].freeze

      attr_reader :mode

      def initialize(family, unit)
        @family = family
        @mode = family == "story" ? story_layout(unit) : BY_FAMILY[family]
      end

      def initial_pencil
        return if UNASSISTED.include?(@family)
        return :evidence if %w[access document].include?(@family)

        { scene: :picture, table: :grid, parcel: :evidence }.fetch(mode, mode)
      end

      def alternatives(targets)
        views = []
        views << :structured if targets.include?("structured") && table_alternative?
        views << :pictorial if targets.include?("pictorial") || (targets.include?("concrete") && mode == :compare)
        views.concat(%i[fact compare]) if @family == "reason"
        views
      end

      private

      def story_layout(unit)
        %w[CI CP2].include?(unit.grade_level.code) ? :scene : :links
      end

      def table_alternative?
        !%i[table pattern legend].include?(mode) && (mode != :scene || @family == "clarify")
      end
    end
  end
end
