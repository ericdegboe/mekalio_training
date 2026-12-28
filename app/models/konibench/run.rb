module Konibench
  class Run < ApplicationRecord
    belongs_to :primary_judge_model, class_name: "Konibench::Model"
    belongs_to :simulator_model, class_name: "Konibench::Model", optional: true
    belongs_to :launched_by, -> { readonly }, class_name: "::User", optional: true, autosave: false
    has_many :run_banks, -> { order(:position) }, inverse_of: :run
    has_many :banks, through: :run_banks
    has_many :executions
    has_many :leaderboard_entries
  end
end
