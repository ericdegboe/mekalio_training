module Admin
  module Konibench
    class ExecutionsController < BaseController
      def index
        redirect_to admin_konibench_runs_path
      end

      def show
        @execution = ::Konibench::Execution.preload(:tutor_model, :execution_turns,
          scenario: [:grade_level, :criteria], judgments: [:reviewer_user, :judgment_checks]).find(params[:id])
        @run = ::Konibench::Run.select(:id, :name).find(@execution.run_id)
        @scenario = @execution.scenario
        @turns = @execution.execution_turns
        @ratings = [@execution.official, @execution.audit].compact +
          @execution.judgments.select(&:reviewer_user_id).sort_by(&:judged_at)
      end
    end
  end
end
