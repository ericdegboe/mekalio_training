module ReadingDisplayHelper
  def reading_parameters(exercise)
    Array(exercise.payload.dig("steps", 0, "data", "parameters")).to_h { |p| p.values_at("id", "value") }
  end

  def reading_case_options(fields)
    fields.map { |field| field.fetch("options") }.find do |options|
      options.any? && options.each_with_index.all? { |label, index| label == "Case #{index + 1}" }
    end || []
  end

  def reading_typography?(params)
    params.keys.any? { |key| key.start_with?("framed_", "underline", "weight_", "split_after_") }
  end

  def reading_instructions(exercise, parameters)
    bank = exercise.template_payload&.dig("variables", "case", "source").to_s
    riddle = bank.start_with?("meanings.") || %w[new_words rare_words].include?(bank)
    script = parameters["instruction_script"].to_s.strip
    prompt = exercise.payload.dig("steps", 0, "prompt").to_s.strip
    cues = []
    if script.present? && (riddle || script.squish != prompt.squish)
      cues << { role: "Consigne", field_id: "instruction", text: script }
    end
    Array(exercise.payload.dig("interaction", "fields")).each do |field|
      text = parameters["instruction_script_#{field['id']}"].to_s.strip
      cues << { role: field["label"], field_id: field["id"], text: text } if text.present?
    end
    cues
  end

  def reading_text(text, params, options: [])
    numbered = options.any? && options.each_with_index.all? { |label, i| label == "Case #{i + 1}" }
    return text unless numbered || reading_typography?(params)
    # The CI tokenizer treats the elided article as a token and preserves
    # its apostrophe. Punctuation and separators never occupy a position.
    lines = text.split("\n")
    # A quoted article is the model in the two-spot task. Its public
    # support can lack the framing hint carried by other CI models.
    if numbered && lines.size == 2 && lines.first.strip.match?(/\A«\s*l[’']\s*»\z/i) &&
        !params.key?("framed_token") && case_tokens(lines.last, true).size == options.size
      params = params.merge("framed_token" => 1)
    end
    pattern = params["framed_token"] ? /(l[’']|\p{L}+)/i : /(\p{L}+)/
    safe_join(lines.each_with_index.map do |line, row|
      if numbered && row == lines.size - 1
        cases = reading_cases(line, params, row, options.size)
        next cases if cases
      end
      number = 0
      safe_join(line.split(pattern).map.with_index do |part, index|
        next part if index.even?
        number += 1
        classes = []
        classes << "framed-word" if row.zero? && [params["framed_word"], params["framed_token"]].include?(number)
        classes << "underlined-word" if row.zero? && params["underlined_word"] == number
        style = params["weight_line#{row + 1}_#{number}"]
        classes << "weight-#{style}" if %w[regular bold].include?(style)
        word = row == lines.size - 1 ? reading_segments(part, number, params) : part
        classes.empty? ? word : tag.span(word, class: classes)
      end)
    end, tag.br)
  end

  def reading_option(option, field, number, params)
    style = params["weight_#{field['id']}_#{number}"]
    value = %w[word parts].include?(field["id"]) ? reading_segments(option, number, params) : option
    %w[regular bold].include?(style) ? tag.span(value, class: "weight-#{style}") : value
  end

  def reading_segments(word, number, params)
    if (position = params["underline_word_#{number}"])
      index = position - 1
      safe_join([word[0...index], tag.u(word[index], class: "underlined-letter"), word[position..]])
    elsif (split = params["split_after_#{number}"])
      safe_join([word[0...split], tag.span("", class: "split-mark", aria: { hidden: true }), word[split..]])
    else
      word
    end
  end

  private

  def case_tokens(line, split_article)
    tokens = line.split(/[[:space:]·]+/).reject { |word| %w[« »].include?(word) }
    return tokens unless split_article

    tokens.flat_map { |word| word.split(/(?<=\Al[’'])/i) }
  end

  # Only the response line is numbered. Leave the original text intact if
  # it cannot be matched one-to-one to the case buttons.
  def reading_cases(line, params, row, count)
    tokens = case_tokens(line, params["framed_token"])
    return unless tokens.size == count

    cells = tokens.each_with_index.map do |token, i|
      number = i + 1
      weight = params["weight_line#{row + 1}_#{number}"]
      classes = ["case-value"]
      classes << "weight-#{weight}" if %w[regular bold].include?(weight)
      value = tag.span(reading_segments(token, number, params), class: classes)
      tag.span(safe_join([tag.small(number), value], " "), class: "reading-case")
    end
    tag.span(safe_join(cells), class: "reading-cases")
  end
end
