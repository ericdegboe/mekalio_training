module Expert
  class BaseController < ApplicationController
    before_action :require_expert_space!
    layout "expert"

    helper_method :expert_nav_counts

    private

    def expert_nav_counts
      @expert_nav_counts ||= begin
        assignments = current_user.mission_assignments.includes(:mission).where(missions: { status: "active" })
        {
          open_missions: assignments.where.not(status: "completed").count,
          total_reviews: current_user.teacher_reviews.submitted.entered_by_reviewer.count
        }
      end
    end
  end
end
