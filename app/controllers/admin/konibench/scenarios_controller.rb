module Admin
  module Konibench
    class ScenariosController < BaseController
      PAGE_SIZE = 20
      FILTERS = %i[subject bloc exercise_format split program_track bank_id].freeze
      before_action :read_filters

      def index
        @banks = ::Konibench::Bank.where(status: "frozen").order(:code)
        list = ::Konibench::Scenario.where(bank: @banks).where(@filters.slice(*FILTERS))
        list = list.where(grade_level: GradeLevel.where(code: @filters[:grade])) if @filters[:grade]
        if @filters[:q]
          term = "%#{ApplicationRecord.sanitize_sql_like(@filters[:q])}%"
          list = list.where("scenario_code ILIKE :q OR visible_common_payload->>'enonce' ILIKE :q", q: term)
        end
        @count = list.count
        @pages = [(@count.to_f / PAGE_SIZE).ceil, 1].max
        @page = @filters[:page].to_i.clamp(1, @pages)
        @scenarios = list.select(:id, :grade_level_id, :scenario_code, :subject, :bloc, :exercise_format,
          :split, :program_track, :visible_common_payload).includes(:grade_level)
          .order(:id).offset((@page - 1) * PAGE_SIZE).limit(PAGE_SIZE)
      end

      def show
        @scenario = ::Konibench::Scenario.joins(:bank).merge(::Konibench::Bank.where(status: "frozen")).find(params[:id])
        if @scenario.pair_code
          @other = @scenario.bank.scenarios.where(pair_code: @scenario.pair_code).where.not(id: @scenario.id).first
        end
      end

      private

      def read_filters
        @filters = params.permit(*FILTERS, :grade, :q, :page).to_h.compact_blank
      end
    end
  end
end
