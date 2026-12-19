# frozen_string_literal: true

# bin/rails runner script/audit_meka_catalogue.rb
# Structural inventory of all roles. Only CP2–CM2 practice goes through the
# answer service. No account, database, tutor, network or persisted output.
require "set"

class MekaCatalogueAudit
  PRIVATE_KEYS = %w[answer expected correction reponse solution justification explanation steps
    pedagogy hints hint forbidden source renderer order ordre anchor ancre stop moved].to_set.freeze
  TRIAL = "Je compare les indices."
  TEACHER_NOTE = /(?:\A|[.!?]\s+)(?:Vérifier la cohérence avec la réponse attendue|Accepter\b|Vérifier si la bande proposée suffit)/i

  class Pupil
    attr_reader :progress
    def initialize = @progress = { "primary" => { "unlocked" => "CM2" }.freeze }
    def id = 1
    def with_lock = yield
    def update!(progress:) = @progress = progress
  end

  def initialize
    @nodes = Meka::Catalogue.nodes
    @counts = %i[source grade subject role phases controls results].to_h { |key| [key, Hash.new(0)] }
    @codes = Set.new
    @units = Set.new
    @practice = Hash.new { |h, unit| h[unit] = [] }
  end

  def run
    Meka::Catalogue.each { |item| inspect_item(item) }
    check(:coverage, @units == @nodes.keys.to_set && @practice.keys.to_set == @units.reject { |u| u.start_with?("CI-") }.to_set)
    @practice.each { |unit, items| play(unit, items) }
    @counts.merge(ok: true, schema: Meka::Exercise::SCHEMA, items: @codes.size, units: @units.size,
      prerequisites: @nodes.values.sum { |node| node.fetch("prerequis").size },
      practice_units: @practice.size, practice_round_trips: @counts[:results].values.sum,
      limits: "Structure CI et autres rôles. Pratique CP–CM2 en mémoire, sans navigateur. " \
        "La concordance avec le corrigé ne prouve pas sa justesse pédagogique.")
  end

  private

  def check(category, condition)
    throw :audit_failure, { ok: false, check: category } unless condition
  end

  def public_only?(value)
    case value
    when Hash then value.all? { |key, child| !PRIVATE_KEYS.include?(key.to_s) && public_only?(child) }
    when Array then value.all? { |child| public_only?(child) }
    else true
    end
  end

  def inspect_item(item)
    node = @nodes.fetch(item.unit)
    check(:fields, item.interaction[:kind] == "fields" && item.interaction.fetch(:fields).size == 1 &&
      item.primary_field[:id] == "answer" && item.primary_field[:required])
    check(:date_type, item.primary_field[:kind] != "date" || item.primary_field[:type] == "date_calendaire")
    restored = Meka::Exercise.from_record(JSON.parse(JSON.generate(item.record)))
    check(:round_trip, restored.revision == item.revision)
    check(:round_trip_record, restored.record == item.record)
    if item.source[:kind] == "catalogue" && item.practice?
      expected_status = item.primary_field[:manual] ? "revue" : "juste"
      verdict = Meka::Grading.grade(restored, sample(restored, restored.primary_field))
      check(:grade_after_round_trip, verdict[:status] == expected_status)
      @counts[:graded_after_round_trip] = @counts.fetch(:graded_after_round_trip, 0) + 1
    end
    if item.source[:kind] == "ci"
      check(:round_trip_browser, Meka::CiAdapter.browser_item(restored, "beef") == Meka::CiAdapter.browser_item(item, "beef"))
    end
    check(:duplicate, @codes.add?(item.code))
    check(:identity, item.revision.match?(/\A[0-9a-f]{64}\z/) &&
      node.values_at("id", "classe", "matiere") == [item.unit, item.grade, item.subject])
    check(:links, item.prerequisites == node.fetch("prerequis") && item.prerequisites.all? { |id| @nodes.key?(id) })
    @units.add(item.unit)
    @counts[:source][item.source.fetch(:kind)] += 1
    %i[grade subject role].each { |key| @counts[key][item.public_send(key)] += 1 }
    item.steps.each_index do |index|
      view = item.public_step(index)
      phase = index == item.steps.length - 1 ? "answer" : "observe"
      check(:projection, public_only?(view) && view[:phase] == phase && view.slice(*item.identity.keys) == item.identity)
      check(:stage, view[:interaction] == (phase == "observe" ? { kind: "observe" } : item.interaction))
      @counts[:phases][phase] += 1
    end
    @practice[item.unit] << item if item.practice? && item.grade != "CI"
  end

  def play(unit, items)
    pupil = Pupil.new
    service = Ci::PrimaryPractice.new(pupil, unit)
    state = service.current
    items.each_with_index do |item, index|
      check(:position, state[:total] == items.length && state[:index] == index + 1 && state[:status].nil?)
      item.steps.each_index do |stage|
        expected = item.public_step(stage)
        field = expected.dig(:interaction, :fields, 0)
        if field && field[:kind] == "choice"
          displayed = state.dig(:interaction, :fields, 0, :options)
          check(:choice_set, displayed.tally == field[:options].tally)
          expected[:interaction] = expected[:interaction].merge(fields: [field.merge(options: displayed)])
        end
        check(:visible, public_only?(state) && state.slice(*expected.keys) == expected)
        next if state[:phase] == "answer"
        observation = { "text" => TRIAL } unless state[:mask]
        state = service.submit(turn: state.fetch(:turn), command: "reveal", answer: observation)
        check(:reveal, state[:initial_text] == observation&.fetch("text"))
      end
      answer = sample(item, state.dig(:interaction, :fields, 0))
      if ENV["MEKA_CHECK_RETRIES"] == "1" && !item.primary_field[:manual]
        check_retries(unit, pupil, state, answer)
      end
      result = service.submit(turn: state.fetch(:turn), command: "answer", answer: answer)
      status = item.primary_field[:manual] ? "review" : "correct"
      check(:verdict, result[:phase] == "complete" && result[:status] == status &&
        result[:submitted] == answer)
      check(:stable_controls, result[:interaction] == state[:interaction])
      check_feedback(item, result)
      @counts[:controls][item.primary_field.fetch(:kind)] += 1
      @counts[:results][status] += 1
      state = service.submit(turn: result.fetch(:turn), command: "advance")
      check(:progress, pupil.progress.except("practice") == { "primary" => { "unlocked" => "CM2" } })
    end
    check(:wrap, state[:index] == 1 && state[:code] == items.first.code && state[:status].nil? && public_only?(state))
  end

  # Branch from the same position without changing the main pupil's answers.
  # Only practice controls get exercised. No stored accounts or training data.
  def check_retries(unit, pupil, state, correct)
    other = Pupil.new
    other.update!(progress: pupil.progress.deep_dup)
    service = Ci::PrimaryPractice.new(other, unit)
    control = state.dig(:interaction, :fields, 0)
    wrong = case control.fetch(:kind)
    when "number" then { "text" => "9876543210987654321" }
    when "date" then { "text" => "7" }
    when "choice" then { "choice" => (correct.fetch("choice") + 1) % control[:options].size }
    when "order" then { "order" => correct.fetch("order").rotate }
    else raise ArgumentError
    end
    4.times do |i|
      state = service.submit(turn: state.fetch(:turn), command: "answer", answer: wrong)
      check(:retry, state[:errors] == i + 1 && state.dig(:interaction, :fields, 0) == control)
      check(:early_reveal, state[:status] == "incorrect" && public_only?(state)) if i < 3
    end
    check(:demonstration, state[:status] == "demonstrated" && state == service.current)
    lines = state.fetch(:steps)
    check(:pupil_steps, lines.any? && lines.all? { |s| s.match?(/[[:alnum:]]/) && !s.match?(TEACHER_NOTE) })
    begin
      service.submit(turn: state.fetch(:turn), command: "answer", answer: correct)
      check(:fifth_attempt, false)
    rescue Ci::Answer::Invalid
      @counts[:four_errors_checked] = @counts.fetch(:four_errors_checked, 0) + 1
    end
  end

  def check_feedback(item, result)
    key = item.correction.fetch(:answer)
    solution = result.fetch(:solution)
    # A model answer can contain private marking notes. A closed answer must
    # stay identical and a comparison must still use the supplied source text.
    if item.primary_field[:manual] && key.match?(TEACHER_NOTE)
      check(:comparison, solution.present? && solution.split(/(?<=[.!?])\s+/).all? { |part| key.include?(part) })
    else
      check(:solution, solution == key)
    end
    check(:learner_feedback, [solution, result[:explanation]].none? { |s| s.match?(TEACHER_NOTE) })
    return if item.primary_field[:manual]
    steps = Meka::PupilCorrection.new(item.correction).display(demonstrated: true).fetch(:steps)
    check(:worked_steps, steps.any? && steps.all? { |s| s.match?(/[[:alnum:]]/) && !s.match?(TEACHER_NOTE) })
  end

  # Round-trip the canonical target of a closed card. Open cards get a legal
  # neutral action, for which no automatic verdict should be emitted.
  def sample(item, control)
    target = item.correction.fetch(:answer)
    options = control[:options]
    answer = case control.fetch(:kind)
    when "number", "date" then { "text" => target }
    when "text" then { "text" => TRIAL }
    when "choice" then { "choice" => control[:manual] ? 0 : options.index(target) }
    when "widget" then { "selected" => [0] }
    when "order"
      order = item.correction[:order] || target.split(/\s*•\s*/)
      indices = options.each_index.group_by { |i| options.fetch(i) }
      { "order" => order.map { |label| indices.fetch(label).shift } }
    when "select"
      scene = item.steps.last.fetch(:scene)
      first, last = control.fetch(:ranges).first
      unless control[:manual]
        first = scene.index(target)
        last = first + target.length
      end
      { "start" => first, "end" => last }
    end
    answer["text"] = TRIAL if control[:explain]
    answer
  end
end

begin
  report = catch(:audit_failure) { MekaCatalogueAudit.new.run }
rescue StandardError => error
  # Exceptions can contain protected identifiers or source fragments.
  report = { ok: false, exception: error.class.name }
end
puts JSON.pretty_generate(report)
exit 1 unless report[:ok]
