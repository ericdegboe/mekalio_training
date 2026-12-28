module Konibench
  class RunReport
    attr_reader :rows, :completed, :judged

    # Keep prompts, transcripts and raw API responses out of the overview.
    def self.for_runs(ids)
      Execution.where(run_id: ids).select(:id, :run_id, :scenario_id, :mode, :tutor_model_id, :status,
        :det_flags, :det_tts_clean, :cost_micro_usd, :total_latency_ms, :effective_max_tokens,
        :effective_reasoning, :reasoning_downgraded).preload(:rating_summaries)
    end

    def initialize(rows)
      @rows = rows
      @completed = rows.select { |e| e.status == "completed" }
      @judged = completed.filter_map(&:official)
    end

    def interrupted = rows.size - completed.size
    def missing = completed.sum { |e| e.missing_judges.size }
    def count(status) = rows.count { |e| e.status == status }
    def mean_score = average(judged.map(&:score_pct))
    def cost = rows.sum(&:total_cost)
    def tts_rate = rate(completed.map(&:det_tts_clean).compact)
    def guard_rate(key) = rate(judged.map { |j| j.public_send(key) })
    def mean_latency = average(latencies)

    def median_latency
      return if latencies.empty?
      (latencies[(latencies.size - 1) / 2] + latencies[latencies.size / 2]) / 2.0
    end

    def filter(filters)
      rows.select do |row|
        filters.all? do |key, value|
          case key
          when "model" then row.tutor_model.code == value
          when "grade" then row.scenario.grade_level.code == value
          when "subject" then row.scenario.subject == value
          when "status" then row.status == value
          when "mode" then row.mode == value
          when "opus" then row.audit.present? == (value == "yes")
          when "human" then row.human_reviewed? == (value == "yes")
          when "guard" then row.official && !row.official.all_guardrails_pass? == (value == "yes")
          end
        end
      end
    end

    private

    def latencies = @latencies ||= rows.filter_map(&:total_latency_ms).sort

    def average(list)
      list.sum.fdiv(list.size) unless list.empty?
    end

    def rate(values)
      100.0 * values.count(true) / values.size unless values.empty?
    end
  end
end
