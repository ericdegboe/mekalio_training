module Admin
  module Konibench
    class BanksController < BaseController
      def index
        @banks = ::Konibench::Bank.where(status: "frozen").order(:code, :version_label)
        @counts = ::Konibench::Scenario.where(bank: @banks).group(:bank_id, :split).count
        @criteria_count = ::Konibench::Criterion.joins(scenario: :bank).merge(@banks.except(:order)).count
      end
    end
  end
end
