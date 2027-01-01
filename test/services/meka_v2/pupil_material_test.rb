# frozen_string_literal: true

require "test_helper"

class MekaV2::PupilMaterialTest < ActiveSupport::TestCase
  Board = MekaV2::Pupil::ReaderBoard
  Document = MekaV2::Pupil::ReadingDocument

  setup do
    User.create!(name: "Contrôle élève", email: "controle-supports@example.test",
      password: "Des supports lisibles 2026", role: "admin")
  end

  test "book demonstrations quote the back of the selected book, never a neighbouring cover" do
    unit = import("R-CM1-T07")
    count = 0
    each_instance(unit) do |card|
      previous = card.payload.deep_dup
      data = card.payload.dig("steps", 0, "data")
      p = data.fetch("parameters").to_h { |param| param.values_at("id", "value") }
      key = card.payload.dig("correction", "controls", 0, "reference")
      slot = 4.times.find { |i| [p["cover_#{i}"], p["spine_#{i}"]].include?(key) }
      shown = MekaV2::Tutor.new.call(exercise: card, field: nil, mode: :demonstration, numero_erreur: 4)
      assert_equal "La présentation de « #{p.fetch("cover_#{slot}")} » pose la bonne question. #{p.fetch("back_#{slot}")}", shown[2]
      assert_equal shown, Document.book_steps(shown, data)
      assert_equal previous, card.payload
      count += 1 if shown[2] != previous.dig("correction", "steps", 2)
    end
    assert_equal(unit.lessons.sole.version_number >= 2 ? 0 : 18, count)
  end

  test "the pupil and tutor see the actual documentary evidence for all six sets and worked examples" do
    count = 0
    Document::CODES.each do |code|
      unit = import(code)
      each_instance(unit) do |card|
        board = Board.new(card, theme: "light").call
        check_document(code, board, card.payload.dig("steps", 0, "data"))
        assert_equal [Document.transcript(board["document"])], board.fetch("reading_alts")
        count += 1
      end
      lesson = unit.lessons.sole
      examples = lesson.autonomy_contract.fetch("lesson_cards").select { |row| row["slot"] == "example" }
      assert_equal 2, examples.size
      examples.each do |example|
        board = Board.reading_example(lesson, example["index"] - 1, theme: "dark")
        check_document(code, board, example.fetch("data"))
      end
    end
    assert_equal 144, count
  end

  test "each comic comes from its own public or guided strip and omits the response area" do
    unit = import("R-CP2-T03")
    count = 0
    each_instance(unit) do |card|
      support = card.payload.dig("source", "support", "text")
      board = Board.new(card, theme: "light").call
      assert board["comic"], card.code
      assert_equal support.split("\n\n"), board.fetch("reading_alts")
      check_strips(board)
      count += 1
    end
    assert_equal 24, count
    2.times { |n| check_strips(Board.reading_example(unit.lessons.sole, n, theme: "dark")) }
    stale = unit.exercises.first
    stale.provenance = stale.provenance.merge("blind_id" => unit.exercises.last.provenance.fetch("blind_id"))
    assert_nil MekaV2::SealedReader.reading_svg(stale)
  end

  test "five separate tokens and five answers in the CI elision variant" do
    unit = import("R-CI-D08")
    card = unit.exercises.find_by!(code: "R-CI-D08-E05")
    row = variants(unit).find { |r| r["reference_id"] == card.code }.fetch("versions").find { |v| v["seed"] == 7 }
    card.payload = row.fetch("exercise")
    task = MekaV2::Pupil::Task.new(card)
    helpers = ApplicationController.helpers
    html = helpers.reading_text(task.support.fetch("text"), helpers.reading_parameters(card),
      options: helpers.reading_case_options(task.fields))
    result = Nokogiri::HTML.fragment(html)
    assert_equal "l’", result.at_css(".framed-word").text
    assert_equal %w[L’ enfant écoute l’ histoire.], result.css(".case-value").map(&:text)
    assert_equal "« [encadré: l’] »\n1 L’ · 2 enfant · 3 écoute · 4 l’ · 5 histoire.",
      MekaV2::Pupil::ReadingTranscript.new(task).support(task.support.fetch("text"))
  end

  test "all CI demonstrations with a sign, dots or a sound diagram retain the steps and the solution" do
    seen = 0
    %w[M-CI-N05 R-CI-D03 R-CI-P02 R-CI-P04 R-CI-P07 R-CI-P08 R-CI-P09].each do |unit_code|
      unit = import(unit_code)
      codes = unit.exercises.select do |reference|
        key = reference.payload.fetch("correction")
        (key["steps"] + [key["answer"]]).any? { |text| text.match?(/\A[^[:alnum:]]*[●◉<>=][^[:alnum:]]*\z/) }
      end.map(&:code)
      each_instance(unit) do |card|
        next unless codes.include?(card.code)

        shown = MekaV2::Tutor.new.call(exercise: card, field: nil, mode: :demonstration, numero_erreur: 4)
        refute_empty shown, card.code
        assert_includes shown, card.payload.dig("correction", "answer")
        assert shown.any? { |step| step.match?(/[[:alpha:]]/) }, card.code
        seen += 1
      end
    end
    assert_equal 72, seen
  end

  private

  def import(code)
    prefix, grade = code.split("-")
    MekaV2::Importer.new(subject: prefix == "R" ? "READ" : "MATH", grade: grade, lot: code).run!
    CurriculumUnit.find_by!(code: code)
  end

  def variants(unit)
    directory = MekaV2::Sources.units(unit.subject, unit.grade_level.code).join(unit.code)
    data = MekaV2::Sources.json(directory.join("variants.json"))
    data["variants"] || data.fetch("models")
  end

  def each_instance(unit)
    by_code = variants(unit).index_by { |r| r["reference_id"] }
    unit.exercises.each do |reference|
      yield reference
      by_code.fetch(reference.code).fetch("versions").each do |v|
        variant = reference.dup
        variant.curriculum_unit = unit
        variant.payload = v.fetch("exercise")
        variant.provenance = reference.provenance.merge("blind_id" => v["blind_id"])
        variant.revision = Meka::Exercise.digest(variant.payload)
        yield variant
      end
    end
  end

  def check_document(code, board, data)
    public_values = data.fetch("parameters").to_h { |parameter| parameter.values_at("id", "value") }
    document = board.fetch("document")
    body = Document.transcript(document)
    if document["rows"]
      assert_equal 4, document["columns"].length
      assert_equal 4, document["rows"].length
      document["rows"].each_with_index do |row, i|
        assert_equal (0..4).map { |j| public_values.fetch("cell_#{i + 1}_#{j}") }, row
      end
    else
      assert_equal 4, document.fetch("cards").length
    end
    public_values.each do |key, text|
      next unless key.match?(/\A(?:cover|back|spine|word|meaning|start|chapter|glossary|tool|term|entry|page|tag|note|product|unit|period|day)_\d/)
      assert_includes body, text.to_s, "#{code} #{key}"
    end
  end

  def check_strips(board)
    assert board.fetch("comic")
    assert_equal board.fetch("reading_alts").size, board["drawings"].size
    board["drawings"].each_with_index do |uri, index|
      header, data = uri.split(",", 2)
      source = header.end_with?(";base64") ? Base64.decode64(data) : URI::RFC2396_PARSER.unescape(data)
      svg = Nokogiri::XML(source) { |config| config.strict.nonet }
      assert_equal "http://www.w3.org/2000/svg", svg.root.namespace&.href
      pictures = svg.xpath("//*[local-name()='image']")
      assert_equal 4, pictures.size
      assert pictures.all? { |picture| MekaV2::Pupil::ReadOnlySvg::PNG.match?(picture["href"]) }
      ids = pictures.map { |picture| "##{picture['id']}" }
      references = svg.xpath("//*[local-name()='use']").map { |node| node["href"] }
      assert_equal ids.sort * 2, references.each_slice(4).flat_map(&:sort)
      labels = svg.xpath("//*[local-name()='text']")
      assert_equal board["drawings"].one? ? 9 : 10, labels.size
      labels.each do |word|
        next if ["En haut", "En bas"].include?(word.text)
        assert_includes board.fetch("reading_alts")[index], word.text.strip
      end
    end
  end
end
