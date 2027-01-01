# frozen_string_literal: true

# Validate the geometry drawn in a frame independently of its spoken caption.
module MathDemonstrationChecks
  def check_illustration(support, id)
    figure = support.notebook_page.figure(:base)
    check_division(support.worked_example, id) if figure.partial == "data"
    case figure
    when MekaV2::Pupil::Mathematics::GridCopy then check_copy(figure, support.worked_example, id)
    when MekaV2::Pupil::Mathematics::Table then check_counts(figure, support.worked_example, id)
    when MekaV2::Pupil::Mathematics::PlaceValue then check_digits(figure, support.worked_example, id)
    when MekaV2::Pupil::Mathematics::Collection then check_collection(figure, support.worked_example, id) unless figure.sharing?
    when MekaV2::Pupil::Mathematics::Ruler then check_ruler(figure, id)
    when MekaV2::Pupil::Mathematics::NumberLine then check_line(figure, support.worked_example, id)
    when MekaV2::Pupil::Mathematics::Calendar then check_dates(figure, support.worked_example, id)
    when MekaV2::Pupil::Mathematics::Cards then check_cards(figure, support.worked_example, id)
    when MekaV2::Pupil::Mathematics::LineDrawing then check_segment(figure, support, id)
    end
  end

  def check_bar_frames(support, id)
    figure = support.notebook_page.figure(:base)
    if figure.template == "two_parts"
      assert_select ".math-join", count: 3
      assert_equal 2, css_select(".math-whole").size, id
      return
    end

    drawn = css_select(".worked-bands")
    assert_equal 3, drawn.size, id
    drawn.each do |frame|
      assert_not_empty frame.css(".math-band"), id
      assert frame.css(".math-part").all? { |node| node["style"].delete_prefix("flex: ").to_f.positive? }, id
    end
    if figure.template == "ribbon_gap"
      expected = figure.columns.last.start_with?("Écart") ? ["", "?"] : ["?", ""]
      assert_equal expected, drawn.first.css(".math-strip").map { |strip| strip.text.strip }, id
    end
    bars = drawn.last.css(".math-strip")
    sizes = bars.map { |node| node.css(".math-part").size }
    lengths = bars.map { |node| node["style"][/width: ([\d.]+)%/, 1].to_f }
    assert lengths.all? { |n| n.positive? && n <= 100 }, id
    check_bar_proportions(figure, support.worked_example.answers, drawn.last, sizes, lengths, id)
  end

  def check_bar_proportions(figure, answers, frame, sizes, lengths, id)
    case frame["data-model"]
    when "fraction"
      top, bottom = figure.values.second.split("/").map(&:to_i)
      assert_equal [bottom], sizes, id
      assert_equal answers.key?("tout") ? bottom : top, frame.css(".has-colour").size, id
    when "blocks"
      assert_equal answers.fetch("parts"), sizes.sum, id
      assert_equal [1, figure.values.last], sizes.sort, id
    when "weights"
      assert_equal figure.values[1...-1], sizes, id
    when "pair"
      assert_in_delta figure.values.second.fdiv(answers.fetch("nombre")), lengths.first / lengths.last, 0.0001, id
    when "balance"
      first, second = answers.key?("premier") ? answers.values_at("premier", "second") : answers.values_at("groupe_a", "groupe_b")
      assert_in_delta first.to_s.tr(",", ".").to_f / second.to_s.tr(",", ".").to_f, lengths.first / lengths.last, 0.0001, id
    end
  end

  def check_copy(figure, example, id)
    _, x, y = figure.rows.last
    sheet = figure.initial
    assert_equal (sheet.width + 1) * (sheet.height + 1), sheet.targets.size, id
    assert_equal 1, sheet.shapes.count { |s| s.kind == :circle }, id
    assert_empty highlights(sheet), id
    path = nil
    [1, 2].each do |stage|
      model, trial = figure.sheets(stage, example, nil)
      path = highlights(trial).map(&:attrs)
      assert_equal stage, highlights(model).size, id
      assert_equal stage, path.size, id
      assert_equal [x, y], path.first.values_at(:x1, :y1), id
    end
    sides = path.map { |line| (line[:x2] - line[:x1]).abs + (line[:y2] - line[:y1]).abs }
    assert_equal [example.answers["largeur"] || example.answers["cote"],
      example.answers["hauteur"] || example.answers["cote"]], sides, id
    final = figure.drawing(3, example)
    outline = final.shapes.find { |shape| shape.kind == :polygon }
    points = outline.attrs.fetch(:points).split.map { |point| point.split(",").map(&:to_i) }
    assert_equal [x, y], points.first, id
    assert points.all? { |a, b| a.between?(0, sheet.width) && b.between?(0, sheet.height) }, id
    assert_equal figure.question.include?("gauche"), points[1].first < x, id
    assert_equal figure.question.include?("haut"), points[2].last < y, id
  end

  def check_counts(figure, example, id)
    worked = MekaV2::Pupil::Mathematics::Tabulation.new(figure, 3, example)
    if (series = worked.series)
      series.each do |label, terms, target|
        assert_equal example.answers.fetch("effectif") { example.answers.fetch(label.downcase) }, terms.count(target), id
        assert_equal example.answers["total"], terms.size, id if example.answers.key?("total")
      end
    elsif figure.display == "table.outcomes" && figure.columns.size == 2
      assert_equal example.answers["total"], worked.table.rows.flatten.count("✓"), id
    elsif figure.template == "choisir_rapport"
      stages = (1..3).map { |n| MekaV2::Pupil::Mathematics::Tabulation.new(figure, n, example).table }
      assert_equal figure.values.values_at(0, 2).map(&:to_s), stages.first.rows.flatten, id
      assert_equal "?", stages.second.rows.last.last, id
      assert_equal example.answers.fetch("prix").to_s, stages.last.rows.last.last, id
    elsif figure.template == "rouler"
      assert_equal example.answers.values.sole, worked.table.rows.first.last.to_i, id
    end
  end

  def check_division(example, id)
    division = example.division
    return unless division

    quotient, remainder = division.dividend.divmod(division.divisor)
    assert_equal quotient.to_s, division.visible(3).map(&:digit).join, id
    assert_equal remainder, division.columns.last.remainder, id
    assert_equal example.answers["quotient"], quotient, id if example.answers.key?("quotient")
    division.columns.each do |column|
      assert_equal column.amount, division.divisor * column.digit + column.remainder, id
      assert_operator column.remainder, :<, division.divisor, id
    end
  end

  def check_dates(figure, example, id)
    return unless %w[calendar.month calendar.months].include?(figure.display)

    answers = example.answers
    expected_years = figure.values.grep(Integer).select { |n| n > 1_000 }.uniq.sort
    days = figure.panels.flat_map(&:cells).map(&:date)
    assert_equal expected_years, days.map(&:year).uniq, id
    assert_equal days.uniq.sort, days, id
    assert_equal (days.first..days.last).to_a, days, id
    focus = figure.focus(example, 2)
    dates = figure.panels(stage: 2).flat_map(&:cells).select { |cell| focus.selected?(cell) }.map(&:date)
    assert_predicate dates, :any?, id
    assert_equal answers["premier"], dates.first.day, id if answers.key?("premier")
    assert_equal answers["jours"], dates.length, id if answers.key?("jours")
    check_date_boundary(figure, dates, answers, id)
  end

  def check_date_boundary(figure, dates, answers, id)
    if answers.key?("possible")
      assert_equal figure.panels.first.cells.last.date, dates.sole, id
      assert_equal answers["possible"] == "Oui", dates.sole.day >= figure.values.first, id
    elsif answers.key?("jour")
      assert_equal figure.values[3], dates.length, id
      boundary = figure.columns.first == "Jour de fin" ? dates.first : dates.last
      assert_equal answers.fetch("jour"), boundary.day, id
    else
      assert_equal figure.endpoints.last, dates.last, id
      assert_includes [figure.endpoints.first, figure.endpoints.first + 1], dates.first, id
    end
  end

  def check_line(figure, example, id)
    assert_nil figure.explanation(0, nil), id
    worked = figure.explanation(3, example)
    if (centuries = worked.centuries)
      assert_equal example.answers.values, centuries.map { |period| period.right / 100 }, id
      assert_equal figure.values.grep(Integer), centuries.map(&:point), id
      assert centuries.all? { |period| period.right - period.left == 99 }, id
    elsif figure.template == "temps_long"
      ticks = figure.ticks_at(3)
      assert_equal ticks.map(&:label), figure.labels_for(ticks, 3, example), id
      converted = figure.units.first == "ans" ? ticks.size - 1 : ticks.last.label
      assert_equal example.answers["duree"], converted, id
    elsif (span = worked.span)
      assert_operator span.divisions, :>, 0, id
      assert_includes 0..100, span.percent, id
      if example.answers.key?("mesure") || example.answers.key?("arrondi")
        expected = example.answers["mesure"] || example.answers["arrondi"]
        assert_equal expected.to_s, span.offset >= 1/2r ? span.right : span.left, id
      end
    elsif (jump = worked.jump)
      assert_equal example.answers["resultat"], jump.last, id
      assert_equal example.answers["etape"], jump[1], id if example.answers.key?("etape")
      assert_equal example.answers["sens"] == "Ajouter", jump.last > jump[1], id if example.answers.key?("sens")
    end
  end

  def check_cards(figure, example, id)
    assert_equal figure.sets, figure.frame(0, nil).sets, id
    shown = figure.frame(3, example).sets.first
    if (order = example.answers["ordre"] || example.answers["sequence"]).is_a?(Array)
      assert_includes [shown.map { |c| c.name.to_s }, shown.map { |c| c.face.to_s }], order, id
    elsif (target = example.answers["motif"])
      empty = figure.sets.first.index { |card| card.face == "?" }
      assert_equal target, shown.fetch(empty).face, id
    end
  end

  def check_segment(figure, support, id)
    assert figure.initial.join, id
    assert_empty highlights(figure.initial), id
    assert_includes figure.description, figure.columns.first, id
    return unless figure.template == "rays"

    answer = solution(support.task).fetch("choix")
    origin, destination = ["O", answer].map do |name|
      figure.initial.targets.find { |point| point.label == "Point #{name}" }
    end
    [2, 3].each do |stage|
      drawing = figure.drawing(stage, support.worked_example)
      segment = highlights(drawing).sole
      assert_equal [origin.x, origin.y, destination.x, destination.y],
        segment.attrs.values_at(:x1, :y1, :x2, :y2), id
    end
  end

  def check_collection(figure, example, id)
    first = figure.frame(1, example)
    second = figure.frame(2, example)
    counts = first.groups.map(&:count)
    assert_equal counts.sum, second.groups.sum(&:count), id
    assert_not first.removed?(0, counts.first - 1), id if counts.first.positive?
    taken = counts.first.times.count { |position| second.removed?(0, position) }
    if figure.stock.kind == "change"
      assert_equal example.answers.fetch("change") == "Moins", taken.positive?, id
      assert_equal example.answers.values.grep(Integer).sole, counts.sum - taken, id
    elsif figure.stock.kind == "removal"
      assert_equal figure.scene.scan(/\d+/).second.to_i, taken, id
    elsif figure.template == "turn"
      assert_equal Array.new(counts.first, counts.size), second.groups.map(&:count), id
    elsif figure.template == "swap_sum"
      assert_equal counts.reverse, second.groups.map(&:count), id
    elsif figure.pairs?
      labels = counts.flat_map { |count| count.times.filter_map { |i| second.pair(i) } }
      assert labels.tally.values.all? { |n| n == 2 }, id
      assert_equal counts.size == 1 ? counts.first / 2 : counts.min, labels.uniq.size, id
    end
  end

  def check_ruler(figure, id)
    last = figure.end_at(nil, 3)
    assert_not figure.highlighted?(last, 0), id
    assert figure.highlighted?(figure.start, 1), id
    assert figure.highlighted?(last, 2), id
    assert_operator figure.position(last), :<=, 100, id
    assert (figure.start..last).all? { |n| figure.highlighted?(n, 3) }, id
  end

  def check_digits(figure, example, id)
    if figure.metric?
      scale = figure.scale
      assert_predicate scale.measures, :any?, id
      scale.measures.each { |_, unit| assert_not_nil scale.position(unit), "#{id} · #{unit}" }
      figure.page.fields.pluck("unit").compact_blank.each { |unit| assert_not_nil scale.position(unit), "#{id} · #{unit}" }
      assert_not_nil scale.quantity.last, id
    end
    entry = figure.entry(3, example)
    assert_not_empty entry.digits, id
    if figure.shifting?
      assert_equal example.answers.fetch("resultat").to_s.delete(",.  "), entry.digits.values.join, id
      assert_equal figure.values.first.to_s.delete(",.  "), figure.entry(1, example).digits.values.join, id
    elsif figure.columns[1] == "Dénominateur demandé"
      assert_equal example.answers.fetch("numerateur"), entry.digits.values.join.to_i, id
    end
    if figure.columns.first == "Nombre" && figure.columns.last == "Unités"
      assert_equal figure.values.first.to_s, entry.digits.values.join, id
    end
    if figure.columns == %w[Centaines Dizaines Unités]
      assert_equal example.answers.fetch("nombre").to_s, entry.digits.values.join, id
    end
    if figure.circled_digit
      original = figure.values.first.to_s[figure.circled_digit]
      product = example.answers.fetch("produit").to_s
      digits = figure.slots.each_index.filter_map { |i| figure.written_at(i, 3, example) }.join
      assert_equal product, digits, id
      assert_equal original, product[figure.circled_digit], id
      assert_equal example.answers.fetch("valeur"), original.to_i * 10**(product.size - figure.circled_digit - 1), id
    end
    return unless figure.interval

    scale = figure.interval
    assert_equal figure.values.last + 1, scale.ticks.size, id
    assert_equal 2, scale.ticks.count { |tick| tick.label.present? }, id
    answer = example.answers.fetch("nombre")
    assert_equal scale.ticks.map(&:label), scale.labels_for(scale.ticks, 2, example), id
    visible = scale.labels_for(scale.ticks, 3, example)
    assert_includes visible, answer, id
    history = figure.marks([]).apply(figure.slots.size + 5)
    marked = figure.marks(history).apply(figure.interval_offset + 1)
    assert_equal "5", figure.marks(marked).digits.first.to_s, id
    assert_equal [figure.interval_offset + 1], figure.marks(marked).selected, id
    assert_equal history, figure.marks(marked).apply(:undo), id
  end

  def highlights(sketch)
    sketch.shapes.select { |shape| shape.kind == :line && shape.attrs[:class] == "trace" }
  end
end
