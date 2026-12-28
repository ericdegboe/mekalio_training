module Konibench
  class Criterion < ApplicationRecord
    self.table_name = "konibench_criteria"

    belongs_to :scenario
    has_many :judgment_checks
  end
end
