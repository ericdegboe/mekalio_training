module Admin
  module Konibench
    class RunsController < BaseController
      PAGE_SIZE = 25

      def index
        @runs = campaigns.order(started_at: :desc, id: :desc).to_a
        groups = ::Konibench::RunReport.for_runs(@runs.map(&:id)).group_by(&:run_id)
        @reports = @runs.index_with { |run| ::Konibench::RunReport.new(groups.fetch(run.id, [])) }
      end

      def show
        @run = campaigns.find(params[:id])
        rows = ::Konibench::RunReport.for_runs(@run.id).preload(:tutor_model, scenario: :grade_level)
          .order(:tutor_model_id, :mode, :scenario_id).to_a
        @report = ::Konibench::RunReport.new(rows)
        @models = rows.group_by(&:tutor_model)
        @modes = rows.group_by { |e| [e.tutor_model, e.mode] }.transform_values { |list| ::Konibench::RunReport.new(list) }
        @filters = params.permit(:model, :mode, :status, :grade, :subject, :opus, :human, :guard).to_h.compact_blank
        selected = @report.filter(@filters)
        @count = selected.length
        @pages = [(@count.to_f / PAGE_SIZE).ceil, 1].max
        @page = params[:page].to_s.to_i.clamp(1, @pages)
        @executions = selected.slice((@page - 1) * PAGE_SIZE, PAGE_SIZE)
      end

      private

      def campaigns
        ::Konibench::Run.select(::Konibench::Run.column_names - %w[traps_gate_results]).preload(:banks)
      end
    end
  end
end
