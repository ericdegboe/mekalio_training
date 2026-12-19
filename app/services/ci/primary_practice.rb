# frozen_string_literal: true

# Learner practice is independent of both the certification QCM and AI training.
# One bounded cursor per unit in the existing family-scoped progress document.
class Ci::PrimaryPractice
  COMPLETE = %w[correct review demonstrated].freeze

  def initialize(child, unit)
    @child = child
    @unit = unit
  end

  def current
    load_cursor
    payload
  end

  def submit(turn:, command:, answer: nil)
    @child.with_lock do
      load_cursor
      raise Ci::Answer::Stale unless turn == token
      case command
      when "listen"
        text = @exercise.steps[stage][:audio]
        raise Ci::Answer::Invalid unless answer.nil? && text.present?
        next { audio: text }
      when "answer" then respond(answer)
      when "reveal" then reveal(answer)
      when "advance", "skip"
        raise Ci::Answer::Invalid unless answer.nil? && complete? == (command == "advance")
        @state = { "index" => (@index + 1) % @bank.length }
        select_card
      else raise Ci::Answer::Invalid
      end

      @state.merge!("revision" => @exercise.revision, "code" => @exercise.code, "sequence" => @sequence + 1)
      @sequence += 1
      practice = @practice.merge(@unit => @state)
      @child.update!(progress: @child.progress.merge("practice" => practice))
      payload
    end
  end

  private

  def load_cursor
    if @unit == Meka::Examples::UNIT
      raise ActiveRecord::RecordNotFound unless Meka::Examples.available?(@child)
      @bank = Meka::Examples.bank
    else
      Ci::PrimaryProgramme.new(@child).authorize_unit!(@unit)
      @node, @bank = Meka::Catalogue.practice(@unit)
    end
    @practice = @child.progress["practice"]
    @practice = {} unless @practice.is_a?(Hash)
    saved = @practice[@unit]
    @state = saved.is_a?(Hash) ? saved.deep_dup : {}
    @sequence = @state.fetch("sequence", 0)
    @sequence = 0 unless @sequence.is_a?(Integer) && @sequence >= 0
    index = @state["index"]
    @state = {} unless index.is_a?(Integer) && index.between?(0, @bank.length - 1)
    select_card
    # A changed document or malformed cursor must never reveal a solution or
    # skip an observation. Reset this card only, leaving sibling units intact.
    @state = { "index" => @index } unless valid_cursor?
  end

  def valid_cursor?
    return false unless @state["revision"] == @exercise.revision && @state["code"] == @exercise.code
    return false unless stage.is_a?(Integer) && stage.between?(0, @exercise.steps.length - 1)
    errors = @state.fetch("errors", 0)
    return false unless errors.is_a?(Integer) && errors.between?(0, 4)
    return false if @state.key?("initial_text") && !@state["initial_text"].is_a?(String)
    if @state.key?("choice_order")
      order = @state["choice_order"]
      return false unless @exercise.primary_field[:kind] == "choice" && order.is_a?(Array) &&
        order.all?(Integer) && order.sort == @exercise.primary_field[:options].each_index.to_a
    end
    status = @state["status"]
    return errors.zero? && !@state.key?("submitted") if status.nil?
    return false unless stage == @exercise.steps.length - 1
    return errors.between?(1, 3) && !@state.key?("submitted") if status == "incorrect"
    return false unless complete? && @state["submitted"].is_a?(Hash) && (status == "demonstrated") == (errors == 4)
    # Recheck stored actions against this exact card and its display order
    # before exposing a completed step, including after browser reload.
    verdict = @adapter.grade(catalogue_answer(@state["submitted"]))
    errors == 4 ? verdict == "incorrect" : status == verdict
  rescue ArgumentError, Ci::Answer::Invalid
    false
  end

  def select_card
    @index = @state.fetch("index", 0) % @bank.length
    card = @bank.fetch(@index)
    @adapter = @unit == Meka::Examples::UNIT ? Meka::Examples.new(card) : Meka::PrimaryAdapter.new(@node, card)
    @exercise = @adapter.exercise
    raise Meka::Catalogue::Unavailable unless @exercise.practice?
  end

  def token
    Digest::SHA256.hexdigest(["practice/3", @child.id, @unit, @exercise.revision, @sequence].join("/"))
  end

  def complete?
    COMPLETE.include?(@state["status"])
  end

  def stage
    @state.fetch("stage", 0)
  end

  def reveal(answer)
    raise Ci::Answer::Invalid if complete? || stage >= @exercise.steps.length - 1
    if @exercise.steps[stage][:mask]
      raise Ci::Answer::Invalid unless answer.nil?
    else
      raise Ci::Answer::Invalid unless answer.is_a?(Hash)
      text = answer["text"]
      raise Ci::Answer::Invalid unless answer.keys == ["text"] && text.is_a?(String) &&
        text.match?(/[^[:space:]\p{Cf}]/) && text.size <= 1200 && !text.match?(/[[:cntrl:]&&[^\n\r\t]]/)
      @state["initial_text"] = text
    end
    @state["stage"] = stage + 1
  end

  def respond(answer)
    raise Ci::Answer::Invalid if complete? || stage != @exercise.steps.length - 1
    status = @adapter.grade(catalogue_answer(answer))
    if status == "incorrect"
      @state["errors"] = @state.fetch("errors", 0) + 1
      status = "demonstrated" if @state["errors"] == 4
    end
    @state["status"] = status
    @state["submitted"] = answer if complete?
  rescue ArgumentError
    raise Ci::Answer::Invalid
  end

  def numbered_options?(options)
    options.all? { |label| label.match?(/\A(?:\((?:[A-Za-z]|\d+)\)|(?:[A-Za-z]|\d+)[[:blank:]]*[).:°–-])[[:blank:]]/) }
  end

  # Legacy choices submit display indices. Pin their original permutation
  # when the first answer is submitted so those indices stay meaningful.
  def choice_order
    @state.fetch("choice_order") do
      options = @exercise.primary_field.fetch(:options)
      indices = options.each_index.to_a
      # Preserve already submitted legacy answers and explicitly numbered lists.
      return indices if complete? || numbered_options?(options)
      indices.shuffle(random: Random.new(token.to_i(16)))
    end
  end

  def display_field(field)
    return field unless field[:type] == "choix"
    options = field.fetch(:options)
    if field[:kind] == "choice"
      return field.merge(options: options.values_at(*choice_order))
    end
    return field if options.size < 2 || numbered_options?(options)

    # Native choices submit labels. Use only stable cursor coordinates and
    # the field id, never the turn token that changes after every answer.
    seed = Meka::Exercise.digest([@child.id, @unit, @index, @exercise.revision, field.fetch(:id)])
    field.merge(options: options.shuffle(random: Random.new(seed.to_i(16))))
  end

  def catalogue_answer(answer)
    return answer unless @exercise.primary_field[:kind] == "choice"
    index = answer["choice"] if answer.is_a?(Hash)
    order = choice_order
    raise Ci::Answer::Invalid unless index.is_a?(Integer) && index.between?(0, order.size - 1)
    @state["choice_order"] = order
    answer.merge("choice" => order.fetch(index))
  end

  def payload
    result = @exercise.public_step(stage).merge(
      turn: token, index: @index + 1, total: @bank.size, status: @state["status"],
      errors: @state.fetch("errors", 0), initial_text: @state["initial_text"], feedback: feedback
    )
    fields = result.dig(:interaction, :fields)
    if fields
      result[:interaction] = result[:interaction].merge(fields: fields.map { |field| display_field(field) })
    end
    if complete?
      result.merge!(phase: "complete", submitted: @state["submitted"])
      result.merge!(Meka::PupilCorrection.new(@exercise.correction).display(demonstrated: @state["status"] == "demonstrated"))
      result[:passage] = @exercise.steps.first.fetch(:scene) if result[:mask]
    end
    result
  end

  def feedback
    case @state["status"]
    when "incorrect"
      # Keep the answer key, worked examples and private tutor notes off the wire.
      ["Relis la consigne et repère ce qu’on cherche.", "Reprends les informations une par une.",
       "Vérifie ta réponse avec les données de départ."][@state["errors"] - 1]
    when "demonstrated" then "Regarde la méthode, puis essaie un autre exercice."
    when "correct"
      if @exercise.correction[:criteria].to_s.match?(/justification/i)
        "Le résultat est juste. Compare aussi ta méthode avec l’explication."
      end
    when "review"
      review_feedback
    end
  end

  def review_feedback
    control = @exercise.primary_field
    if control[:kind] == "select" && !control[:explain]
      return "Voici un exemple. D’autres réponses peuvent convenir."
    end
    if control[:kind] == "choice" && control[:explain]
      target = control[:options].index(@exercise.correction[:answer])
      if target
        selected = choice_order[@state["submitted"]["choice"]]
        return "Ton choix est juste. Compare ton explication avec celle proposée." if target == selected
        return "Revois ton choix, puis compare ton explication avec celle proposée."
      end
    end
    "Lis la proposition et compare avec ton raisonnement."
  end
end
