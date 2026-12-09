module Admin
  class BaseController < ApplicationController
    before_action :require_admin_space!
    layout "admin"

    helper_method :sidebar_counts

    private

    def sidebar_counts
      @sidebar_counts ||= {
        notions: Notion.count,
        student_exercises: Exercise.student_program.count,
        ai_benchmarks: Exercise.ai_benchmarks.count,
        dialogues: SimulatedDialogue.count,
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
