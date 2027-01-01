# frozen_string_literal: true

module MekaV2
  module Pupil
    # One contract for the notebook and the JSONL replay. View changes keep
    # the data on the desk. A pupil never needs to mark the desk to be graded.
    module InteractivePage
      def alternatives(view, study)
        return {} unless study.answering?

        self.class::VIEWS.slice(:base, *alternate_views).except(view)
      end

      def controls(support)
        actions = support.workspace&.controls || []
        return actions if support.study.errors_count.zero? && support.view == :base

        actions + alternatives(support.view, support.study).to_a
      end

      def screen_description(support)
        return demonstration_description if support.study.phase == "demonstration"

        marks = support.workspace
        [support_label(support.view, marks), *marks&.observations].compact_blank.join(" ")
      end

      def support_label(view, _marks)
        self.class::DESCRIPTIONS.fetch(view)
      end
    end
  end
end
