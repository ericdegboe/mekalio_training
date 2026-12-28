module Konibench
  class Execution < ApplicationRecord
    belongs_to :run
    belongs_to :scenario
    belongs_to :tutor_model, class_name: "Konibench::Model"
    has_many :execution_turns, -> { order(:turn_index) }, inverse_of: :execution
    has_many :judgments
    has_many :rating_summaries, -> {
      select(:execution_id, :evaluator_kind, :is_official, :score_pct, :g1_pass, :g2_pass,
        :g3_pass, :all_guardrails_pass, :cost_micro_usd)
    }, class_name: "Konibench::Judgment"

    def ratings = judgments.loaded? ? judgments : rating_summaries
    def official = ratings.find(&:is_official?)
    def audit = ratings.find { |j| j.evaluator_kind == "ai_audit" }
    def human_reviewed? = ratings.any? { |j| j.evaluator_kind == "human_blind" }
    def judge_errors = det_flags&.fetch("judge_errors", {}) || {}
    def simulator_cost = det_flags&.fetch("sim_cost_micro_usd", 0).to_i

    def missing_judges
      return [] unless status == "completed"
      keys = judge_errors.keys
      keys << "astra" unless official
      keys.uniq
    end

    def total_cost
      cost_micro_usd.to_i + simulator_cost + ratings.sum { |j| j.cost_micro_usd.to_i }
    end
  end
end
