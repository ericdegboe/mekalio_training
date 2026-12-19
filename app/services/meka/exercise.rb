# frozen_string_literal: true

require "digest"
require "json"
require_relative "support"

module Meka
  # A single, versioned task. A page can group several tasks by source and
  # reference a shared support. Never serialize the full object to a child.
  class Exercise
    SCHEMA = "meka.exercise/2"
    GRADES = %w[CI CP2 CE1 CE2 CM1 CM2].freeze
    SUBJECTS = %w[MATH READ CT].freeze
    ROLES = %w[PRAC IND RET ASMT ASMT-A ASMT-B HOMEWORK].freeze
    SECTION_ROLES = { "entrainement"=>"PRAC", "evaluation"=>"ASMT", "rappel"=>"RET",
                      "revision"=>"RET", "integration"=>"IND" }.freeze
    CONTROLS = %w[ci number date text choice order select widget].freeze
    CONTROL_KEYS = %i[kind options control audio_only explain manual instruction unit ranges selection].freeze
    FIELDS = %i[code unit grade subject role source skill prerequisites modality steps interaction correction pedagogy].freeze
    TYPES = %w[entier decimal fraction date_calendaire duree choix expression texte_libre trace case_grille passage ordre selection_multiple].freeze
    FIELD_KEYS = %i[id label type unit options required indexing irreducible unit_required cell selection_count].freeze
    NATIVE_TYPES = { "number"=>"number", "date"=>"date_calendaire", "choice"=>"choix", "text"=>"texte_libre",
                     "order"=>"ordre", "select"=>"passage", "widget"=>"selection_multiple", "ci"=>"ci" }.freeze
    attr_reader(*FIELDS, :revision)

    # The catalogue has one response control, including tactile CI controls.
    def self.single(control)
      raise ArgumentError unless control.is_a?(Hash) && NATIVE_TYPES.key?(control[:kind])
      field = { id: "answer", required: true, type: NATIVE_TYPES.fetch(control.fetch(:kind)) }.merge(control)
      { kind: "fields", fields: [field] }
    end

    def primary_field = interaction.fetch(:fields).first
    def document? = source.is_a?(Hash) && source[:kind] == "document"
    def grading_record = record.deep_stringify_keys

    def self.digest(data)
      Digest::SHA256.hexdigest(JSON.generate(canonical(data))).freeze
    end

    # Private interchange between trusted adapters. Never accept a proposed
    # solution from the child's request, even in a structurally valid record.
    def self.from_record(record)
      raise ArgumentError unless record.is_a?(Hash)
      data = record.symbolize_keys
      raise ArgumentError, "Clés d’exercice ambiguës" unless data.size == record.size
      raise ArgumentError, "Version d’exercice inconnue" unless data.delete(:schema) == SCHEMA
      new(**data)
    end

    def initialize(**fields)
      raise ArgumentError, "Champs d’exercice incomplets ou inconnus" unless fields.keys.sort == FIELDS.sort

      FIELDS.each { |key| instance_variable_set(:"@#{key}", immutable(fields.fetch(key))) }
      validate!
      # Cover private grading rules and provenance too. The digest identifies a
      # version, never a permission to read the correction or to train a model.
      @revision = Exercise.digest(record)
      freeze
    end

    def identity
      { schema: SCHEMA, code: code, revision: revision, grade: grade, subject: subject, unit: unit }
    end

    # Stage indices are chosen by the server, never from a request parameter.
    def public_step(index = 0)
      raise ArgumentError unless index.is_a?(Integer) && index.between?(0, steps.length - 1)

      stage = steps.fetch(index)
      return document_step(stage, index) if document?
      final = index == steps.length - 1
      # Expose a listening control, never a dictation transcript. The browser
      # asks for speech separately on a deliberate listening action.
      identity.merge(stage.slice(:scene, :prompt, :mask, :visual)).merge(audio: stage[:audio].present? ? true : nil)
        .merge(phase: final ? "answer" : "observe", interaction: final ? interaction : { kind: "observe" })
    end

    def practice?
      role == "PRAC"
    end

    # For internal audits and future adapters. Rails' default as_json would
    # expose ivars; require an explicit projection instead.
    def as_json(*)
      raise ArgumentError, "Utiliser public_step pour une projection élève"
    end

    def to_json(*)
      raise ArgumentError, "Utiliser public_step pour une projection élève"
    end

    def inspect = "#<#{self.class.name} revision=#{revision}>"

    def record
      { schema: SCHEMA }.merge(FIELDS.to_h { |key| [key, public_send(key)] })
    end

    private

    def initialize_copy(_)
      raise TypeError, "Recharger le contrat avec from_record"
    end

    def document_step(stage, index)
      raise ArgumentError unless %w[a_relire valide].include?(source.dig(:review,:status))
      data = stage.fetch(:data, {})
      raise ArgumentError if data[:image_required] || data[:prompt_state] == "illisible"
      visible = data.slice(:cell,:proposal_to_examine)
      raise ArgumentError if visible.key?(:proposal_to_examine) && !visible[:proposal_to_examine].is_a?(String)
      raise ArgumentError if visible.key?(:cell) && !pair?(visible[:cell])
      final = index == steps.length - 1
      fields = interaction[:fields].map { |field| field.slice(*FIELD_KEYS) }
      view = identity.merge(stage.slice(:scene,:prompt,:mask)).merge(
        phase: final ? "answer" : "observe", data: visible,
        interaction: final ? { kind: "fields", fields: fields } : { kind: "observe" }
      )
      if source[:support]
        hide = stage.fetch(:hide_supports) { stage[:mask] && index.positive? && stage[:scene].blank? }
        view[:supports] = hide ? [] : [Support.project(source[:support])]
      end
      immutable(view)
    end

    def pair?(value)
      value.is_a?(Array) && value.size == 2 && value.all?(Integer) && value.min >= 0
    end

    def validate!
      valid = [code, skill, modality].all? { |v| v.is_a?(String) && v.present? } &&
        (GRADES.include?(grade) || (grade.nil? && source.is_a?(Hash) && document? && unit.nil?)) && SUBJECTS.include?(subject) && ROLES.include?(role) &&
        ((prerequisites.is_a?(Array) && prerequisites.all?(String)) || (document? && unit.nil? && prerequisites.nil?)) &&
        source.is_a?(Hash) && correction.is_a?(Hash) && pedagogy.is_a?(Hash) &&
        valid_control? && valid_origin? &&
        steps.is_a?(Array) && steps.any? && steps.all? do |stage|
          stage.is_a?(Hash) && stage[:scene].is_a?(String) && stage[:prompt].is_a?(String) &&
            stage[:prompt].present? && (stage[:audio].nil? || stage[:audio].is_a?(String)) &&
            [true, false].include?(stage.fetch(:mask, false)) &&
            [true, false].include?(stage.fetch(:hide_supports, false)) &&
            (!stage.key?(:visual) || (source[:kind] == "ci" && CiAdapter.valid_visual?(subject, stage[:visual])))
        end
      raise ArgumentError, "Contrat d’exercice invalide pour #{code}" unless valid
    end

    def valid_origin?
      linked = unit.is_a?(String) && unit.start_with?("#{grade}-")
      if document?
        return false unless source[:origin].is_a?(Hash) && SECTION_ROLES[source[:origin][:section]] == role &&
          source[:origin][:document] == source[:document] && source[:internal] == true &&
          (linked || (unit.nil? && grade.nil?)) &&
          source[:review].is_a?(Hash) && %w[bloque a_relire valide].include?(source.dig(:review,:status)) &&
          correction[:controls].is_a?(Array) && correction[:controls].all? { |c| valid_rule?(c) } &&
          correction[:controls].map { |c| c[:field] }.tally == interaction[:fields].map { |f| f[:id] }.tally
        return steps.is_a?(Array) && steps.all? { |s| s.is_a?(Hash) && s.fetch(:data,{}).is_a?(Hash) }
      end
      if role == "HOMEWORK"
        # Unseen homework does not need a catalogue match or a known solution.
        # A pupil's handwriting is never a reference correction.
        return source[:kind] == "homework" && (unit.nil? || linked) &&
          correction.empty? && primary_field[:manual] == true
      end
      declared_role = code[/-(PRAC|IND|RET|ASMT(?:-[AB])?)-\d+\z/, 1]
      return false if declared_role && declared_role != role
      linked && source[:kind] == (grade == "CI" ? "ci" : "catalogue") &&
        correction[:answer].is_a?(String) && correction[:answer].present?
    end

    def valid_rule?(control)
      return false unless control.is_a?(Hash) && control.key?(:reference)
      if source.dig(:review,:status) == "bloque"
        return control[:mode] == "interdit" && control[:reference].nil?
      end
      return false if source.dig(:review,:conflict)
      return control[:reference].nil? && control[:rule] == "revue" if control[:mode] == "revue"
      return false unless control[:mode] == "automatique" && !control[:reference].nil?
      case control[:rule]
      when "formule" then control[:formula].is_a?(Hash)
      when "expression_structuree" then control[:formula].is_a?(Hash) && control[:model].is_a?(Hash)
      when "ordre", "passage", "selection_multiple", "pliage_cube" then control[:reference].is_a?(Array)
      when "date_calendaire", "choix_unique" then control[:reference].is_a?(String)
      else false
      end
    end

    def valid_control?
      return false unless interaction.is_a?(Hash) && interaction[:kind] == "fields" &&
        (interaction.keys - %i[kind fields grid]).empty?
      fields = interaction[:fields]
      return false unless fields.is_a?(Array) && fields.any? && fields.all?(Hash) &&
        fields.map { |f| f[:id] }.uniq.size == fields.size
      unless document?
        return fields.one? && !interaction.key?(:grid) && primary_field[:id] == "answer" &&
          primary_field[:required] == true && primary_field[:type] == NATIVE_TYPES[primary_field[:kind]] &&
          valid_native?(primary_field.except(:id,:required,:type))
      end
      if interaction[:grid] || fields.any? { |f| f[:type] == "case_grille" }
        support = source[:support]
        return false unless support.is_a?(Hash) && support[:type] == "grille" &&
          interaction[:grid] == support.slice(:columns,:rows,:squares)
      end
      fields.all? do |field|
        (field.keys - FIELD_KEYS).empty? && TYPES.include?(field[:type]) &&
          field[:id].is_a?(String) && field[:id].match?(/\A[A-Za-z0-9_-]+\z/) &&
          field[:label].is_a?(String) && field[:label].present? &&
          (field[:unit].nil? || field[:unit].is_a?(String)) && [true,false].include?(field[:required]) &&
          field[:options].is_a?(Array) && field[:options].all?(String) &&
          (!field.key?(:indexing) || field[:indexing] == "position_zero") &&
          (!field.key?(:cell) || pair?(field[:cell])) &&
          (!field.key?(:selection_count) || (field[:type] == "passage" && field[:selection_count].is_a?(Integer) &&
            field[:selection_count].between?(1,field[:options].size))) &&
          %i[irreducible unit_required].all? { |k| !field.key?(k) || [true,false].include?(field[k]) }
      end
    end

    def valid_native?(interaction)
      return false unless (interaction.keys - CONTROL_KEYS).empty? &&
        CONTROLS.include?(interaction[:kind])
      return false unless %i[manual explain audio_only].all? { |k| [true, false].include?(interaction.fetch(k, false)) }
      return false unless %i[unit instruction control].all? { |k| !interaction.key?(k) || interaction[k].is_a?(String) }
      if interaction[:kind] == "select"
        return false unless %w[word range].include?(interaction.fetch(:selection, "range"))
        ranges = interaction[:ranges]
        return false unless ranges.is_a?(Array) && ranges.any? && ranges.all? { |r|
          r.is_a?(Array) && r.length == 2 && r.all?(Integer) && r.first >= 0 && r.last > r.first
        }
      elsif interaction.key?(:ranges) || interaction.key?(:selection)
        return false
      end
      if %w[choice order widget].include?(interaction[:kind]) || (interaction[:kind] == "ci" && interaction.key?(:options))
        options = interaction[:options]
        return options.is_a?(Array) && options.length >= 2 && options.all? { |s| s.is_a?(String) && s.present? }
      end
      !interaction.key?(:options)
    end

    # Both adapters and JSON imports enter here. Keep one Ruby key convention
    # and only JSON-native scalar values, without borrowing mutable objects.
    def immutable(value)
      case value
      when Hash
        value.each_with_object({}) do |(key, child), result|
          raise ArgumentError, "Clé non sérialisable" unless key.is_a?(String) || key.is_a?(Symbol)
          name = key.to_sym
          raise ArgumentError, "Clés d’exercice ambiguës" if result.key?(name)
          result[name] = immutable(child)
        end.freeze
      when Array then value.map { |v| immutable(v) }.freeze
      when String then value.frozen? ? value : value.dup.freeze
      when Symbol then value.name
      when Integer, TrueClass, FalseClass, NilClass then value
      when Float
        raise ArgumentError, "Nombre non fini" unless value.finite?
        value
      else raise ArgumentError, "Valeur non sérialisable"
      end
    end

    def self.canonical(value)
      case value
      when Hash then value.sort_by { |key, _| key.to_s }.to_h { |k, v| [k, canonical(v)] }
      when Array then value.map { |v| canonical(v) }
      else value
      end
    end
  end
end
