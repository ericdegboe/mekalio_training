module Admin
  class BaseController < ApplicationController
    before_action :require_admin_space!
    layout "admin"

    helper_method :sidebar_counts

    private

    def sidebar_counts
      @sidebar_counts ||= {
        curriculum_units: CurriculumUnitVersion.distinct.count(:notion_id),
        datasets: DatasetVersion.count,
        runs: TrainingRun.count,
        models: ModelVersion.count,
        duels: BlindDuel.count,
        missions: Mission.active.count,
        experts: User.where(role: %w[teacher viewer]).count,
        alerts: BlindDuel.where(status: "open", evaluator_type: "teacher_blind").count
      }
    end
  end
end
