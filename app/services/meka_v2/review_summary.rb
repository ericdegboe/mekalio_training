# frozen_string_literal: true

module MekaV2
  # The admin page compares revision identifiers only. Replay of the full
  # grading suite and receipt verification stay in ReviewConsolidation.
  class ReviewSummary
    attr_reader :current, :proposed, :issues, :lots, :excluded, :training, :recorded, :missing,
      :reserved_memory, :overlaps, :pilot_revisions

    def initialize
      evidence = ReviewEvidence.new.entries
      exclusions = TrainingPolicy.exclusions
      selection = TrainingPolicy.proposal
      @reserved_memory = @overlaps = @pilot_revisions = 0
      @proposed = @excluded = @training = @recorded = 0
      @current = Hash.new(0)
      @lots = Hash.new(0)
      @issues = []
      rows = Exercise.joins(:curriculum_unit).where(role: "LEARNING").order("exercises.code").pluck(
        :id, :code, :status, :revision, :version_number, :training_allowed, "curriculum_units.code",
        Arel.sql("exercises.provenance->>'revision'"), Arel.sql("exercises.review_levels->'receipt'->>'sha256'"))
      @missing = (evidence.keys - rows.map { |row| row[1] }).size
      rows.each do |id, code, status, revision, version, allowed, unit, source, recorded_sha|
        @current[status] += 1
        @training += 1 if allowed
        @excluded += 1 if exclusions.include?(unit)
        @reserved_memory += 1 if selection.fetch("memory_probe").key?(unit)
        @overlaps += 1 if selection.fetch("excluded_for_overlap").include?(code)
        @pilot_revisions += 1 if selection.fetch("exercises")[code] == revision
        entry = evidence[code]
        if !entry&.matches?(unit, source, revision, version)
          problem = "Aucune preuve pour cette révision."
        elsif (recorded_sha && recorded_sha != entry.digest) || (status != "draft" && !recorded_sha)
          problem = "Le justificatif enregistré doit être vérifié."
        else
          @lots[entry.mode] += 1
          @recorded += 1 if recorded_sha
          @proposed += 1 if !recorded_sha && entry.passed? && status == "draft"
          next if entry.passed?
          problem = entry.observations.first.presence || "Nouvelle relecture requise."
        end
        @issues << { id: id, code: code, unit: unit, reason: problem }
      end
    end

    def total = current.values.sum
  end
end
