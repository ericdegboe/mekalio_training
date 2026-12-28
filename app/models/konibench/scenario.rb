module Konibench
  class Scenario < ApplicationRecord
    belongs_to :bank
    belongs_to :grade_level, -> { readonly }, class_name: "::GradeLevel", autosave: false
    belongs_to :curriculum_unit, -> { readonly }, class_name: "::CurriculumUnit", optional: true, autosave: false
    has_many :criteria, -> { order(:position) }, class_name: "Konibench::Criterion", inverse_of: :scenario
    has_many :executions

    def holdout?
      split == "test_reserve"
    end
  end
end
