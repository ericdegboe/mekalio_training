# frozen_string_literal: true

module Meka
  # Group pre-segmented tasks with normalized regions and shared supports.
  # A record represents one page. Document.compile validates across pages.
  class Worksheet
    SCHEMA = "meka.worksheet/2"
    attr_reader :revision, :questions

    def self.from_record(record)
      raise ArgumentError unless record.is_a?(Hash)
      data = record.symbolize_keys
      raise ArgumentError unless data.size == record.size && data.delete(:schema) == SCHEMA && data[:questions].is_a?(Array)
      data[:questions] = data[:questions].map do |question|
        raise ArgumentError unless question.is_a?(Hash)
        q = question.symbolize_keys
        raise ArgumentError unless q.size == question.size
        q[:exercise] = Exercise.from_record(q[:exercise]) if q.key?(:exercise)
        q
      end
      new(**data)
    end

    def initialize(document:, page:, supports:, questions:)
      raise ArgumentError unless document.is_a?(String) && document.present? && page.is_a?(Integer) && page.positive?
      raise ArgumentError unless supports.is_a?(Hash) && supports.all? { |id, text| label?(id) && (label?(text) || (text.is_a?(Hash) && text.stringify_keys["id"] == id)) }
      raise ArgumentError unless questions.is_a?(Array) && questions.any?

      normalized = normalize_supports(supports)
      @document, @page, @supports = document.dup.freeze, page, frozen_copy(normalized)
      @questions = {}
      questions.each do |question|
        raise ArgumentError unless question.is_a?(Hash) && valid_question?(question)
        @questions[question[:id]] = frozen_copy(question)
      end
      validate_local_parents!
      @questions.freeze
      @revision = Exercise.digest(record)
      freeze
    end

    def record
      { schema: SCHEMA, document: @document, page: @page, supports: @supports.deep_dup,
        questions: @questions.values.map { |q| q[:exercise] ? q.merge(exercise: q[:exercise].record) : q }.deep_dup }
    end

    def public_question(id, stage = 0)
      question = @questions.fetch(id)
      # Missing problem data blocks the task. Illegible handwriting alone
      # does not make the printed exercise unusable or supply a solution.
      if question[:clarification] && question[:uncertain_field] != "student_work"
        raise ArgumentError unless stage.is_a?(Integer) && stage.zero?
        return { phase: "clarify", prompt: question[:clarification] }
      end
      exercise = question.fetch(:exercise)
      step = exercise.public_step(stage)
      # Legacy two-stage records use an empty masked scene for recall.
      hide = exercise.steps.fetch(stage).fetch(:hide_supports) do
        step[:mask] && stage.positive? && step[:scene].blank?
      end
      visible = hide ? [] : @supports.values_at(*question.fetch(:supports, [])).map { |s| Support.project(s) }
      step.merge(supports: visible).merge(question.slice(:clarification))
    end

    def as_json(*)
      raise ArgumentError, "Utiliser public_question pour une projection élève"
    end

    def to_json(*)
      raise ArgumentError, "Utiliser public_question pour une projection élève"
    end

    def inspect = "#<#{self.class.name} revision=#{revision}>"

    private

    def initialize_copy(_)
      raise TypeError, "Recharger la feuille avec from_record"
    end

    def validate_local_parents!
      seen = {}
      @questions.each do |key, q|
        child = q[:exercise]
        if child&.document?
          q.fetch(:requires).each do |id|
            next unless @questions.key?(id)
            parent = seen[id]
            raise ArgumentError, "Dépendance locale périmée" unless parent&.document? &&
              child.source.fetch(:required_revisions)[id.to_sym] == parent.revision
            if parent.source.dig(:review,:status) == "bloque" && child.source.dig(:review,:status) != "bloque"
              raise ArgumentError, "Dépendance locale suspendue"
            end
          end
        end
        seen[key] = child
      end
    end

    def normalize_supports(value)
      case value
      when Hash
        value.each_with_object({}) do |(key, item), result|
          raise ArgumentError unless key.is_a?(String) || key.is_a?(Symbol)
          raise ArgumentError if result.key?(key.to_s)
          result[key.to_s] = normalize_supports(item)
        end
      when Array then value.map { |item| normalize_supports(item) }
      when String, Integer, TrueClass, FalseClass, NilClass then value
      when Float then value.finite? ? value : raise(ArgumentError)
      else raise ArgumentError
      end
    end

    def frozen_copy(value)
      case value
      when Hash then value.to_h { |k,v| [frozen_copy(k),frozen_copy(v)] }.freeze
      when Array then value.map { |entry| frozen_copy(entry) }.freeze
      when String then value.dup.freeze
      else value # Validated numbers and immutable Exercise objects.
      end
    end

    def label?(text)
      text.is_a?(String) && text.present?
    end

    def valid_question?(q)
      return false unless (q.keys - %i[id supports requires region exercise clarification uncertain_field student_work]).empty?
      return false unless label?(q[:id]) && !@questions.key?(q[:id])
      # A document compiler resolves cross-page parents and pins their
      # revisions. Local, uncompiled homework only sees earlier questions.
      exercise = q[:exercise]
      if exercise.is_a?(Exercise) && exercise.document?
        origin = exercise.source
        support = origin[:support]
        return false if support && !support.is_a?(Hash)
        ids = support ? [support[:id]] : []
        parents = origin[:required_revisions]
        return false unless q[:id] == exercise.code && origin[:document] == @document &&
          (origin.dig(:origin,:pdf_page) || origin.dig(:origin,:page)) == @page && q[:supports] == ids &&
          (!support || @supports[support[:id]] == support.deep_stringify_keys) &&
          parents.is_a?(Hash) && parents.values.all? { |v| v.is_a?(String) && v.match?(/\A[a-f0-9]{64}\z/) } &&
          q[:requires].is_a?(Array) && q[:requires].all?(String) && q[:requires] == origin[:requires] &&
          q[:requires].sort == parents.keys.map(&:to_s).sort && !q[:requires].include?(q[:id])
      end
      { requires: @questions, supports: @supports }.each do |key, records|
        next if key == :requires && exercise.is_a?(Exercise) && exercise.document?
        ids = q.fetch(key, [])
        return false unless ids.is_a?(Array) && ids.uniq == ids && ids.all? { |id| records.key?(id) }
      end
      if q.key?(:region)
        box = q[:region]
        return false unless box.is_a?(Array) && box.length == 4 &&
          box.all? { |v| (v.is_a?(Integer) || v.is_a?(Float)) && v.finite? && v.between?(0, 1) }
        x, y, w, h = box
        return false unless w.positive? && h.positive? && x + w <= 1 && y + h <= 1
      end
      return false if q.key?(:student_work) && !q[:student_work].is_a?(String)
      if q.key?(:exercise)
        return false unless exercise.is_a?(Exercise) && (exercise.role == "HOMEWORK" || exercise.document?)
        return true unless q.key?(:clarification) || q.key?(:uncertain_field)
        label?(q[:clarification]) && %w[student_work datum].include?(q[:uncertain_field])
      else
        label?(q[:clarification]) && !q.key?(:uncertain_field)
      end
    end
  end
end
