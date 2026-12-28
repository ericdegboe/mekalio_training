module Konibench
  class BlindQueue
    VERSION = "human_blind_v1"

    def initialize(user)
      @user = user
    end

    # Access and eligibility are checked again under lock when a form is submitted.
    def eligible
      Execution.joins(:run, scenario: :bank).where(status: "completed", trace_quality: "complete",
        konibench_runs: { traps_gate_passed: true, status: "completed" },
        konibench_banks: { status: "frozen" },
        konibench_scenarios: { split: %w[dev test_vu], public_exposure: %w[internal_only public_sample] })
        .where("blind_code ~ '^EVAL-[0-9]{3,}$'")
        .select(:id, :run_id, :blind_code, :scenario_id)
    end

    def items
      @items ||= eligible.order(:run_id, :blind_code).to_a
    end

    def reviewed_ids
      @reviewed_ids ||= own_reviews.where(execution_id: items.map(&:id)).pluck(:execution_id).to_set
    end

    def next_item
      items.find { |item| !reviewed_ids.include?(item.id) }
    end

    def find(token)
      items.find { |item| self.class.token(item) == token }
    end

    def self.token(item) = "#{item.run_id}-#{item.blind_code}"

    def own_reviews
      Judgment.where(evaluator_kind: "human_blind", evaluator_key: "human_user_#{@user.id}",
        reviewer_user_id: @user.id, judge_prompt_version: VERSION)
    end

    def save!(id, answers, comment)
      Execution.transaction do
        item = eligible.lock("FOR UPDATE OF konibench_executions").find(id)
        guards, checks = answers.partition { |key, _| %w[G1 G2 G3].include?(key) }
        score = Score.new(item.scenario, guards.to_h, checks.to_h)
        review = own_reviews.find_or_initialize_by(execution_id: id)
        score.save!(review, trace_quality: "complete", is_official: false, finish_reason: nil,
          justification: comment.to_s.strip.presence, judged_at: Time.current)
      end
    end
  end
end
