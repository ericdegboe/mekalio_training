# frozen_string_literal: true

require "test_helper"

class PupilPencilTest < ActiveSupport::TestCase
  Pupil = MekaV2::Pupil
  WORDS = %w[Afi parle avec Nadège].freeze

  test "erasing either end of the first link preserves the other pairs and undo restores the original link" do
    page = Struct.new(:passage).new(Struct.new(:lines).new([WORDS.join(" ")]))
    table = Pupil::NotebookTable.new("columns" => ["Nom", "Fait"], "rows" => WORDS.each_slice(2).to_a)

    check_pairs { |history| Pupil::PassageWorkspace.new(page, :links, history) }
    check_pairs { |history| Pupil::ReasoningMarks.new(table, history, :links, :base) }
    check_pairs { |history| Pupil::ReasoningMarks.new(table, history, :compare, :base) }
    check_pairs { |history| Pupil::Mathematics::Marks.new(:base, history, WORDS, mode: :pairs, cue: "Relie.") }
  end

  test "selecting a sorting card groups the whole observation without changing the printed rows" do
    rows = [["Chat", "Yeux fermés"], ["Chien", "Yeux ouverts"]]
    table = Pupil::NotebookTable.new("columns" => %w[Animal Détail], "rows" => rows)
    build = ->(history) { Pupil::ReasoningMarks.new(table, history, :sort, :base) }
    marks = build.call([])
    assert_equal 2, marks.controls.size
    selected = build.call(marks.apply(1))
    assert_equal ["Chien · Yeux ouverts"], selected.places
    assert_equal rows, table.rows
    assert_empty build.call(selected.apply(:reset)).places
  end

  private

  def check_pairs
    layer = yield([])
    [3, 1, 2, 0].each { |i| layer = yield(layer.apply(i)) }
    assert_equal [2, 1, 2, 1], (0..3).map { |i| layer.number(i) }

    [1, 3].each do |endpoint|
      erased = yield(layer.apply(endpoint))
      assert_equal [2, 0], erased.selected
      assert_equal erased.number(2), erased.number(0)
      assert_equal layer.selected, yield(erased.apply(:undo)).selected
    end
    unfinished = yield(layer.apply(:undo))
    assert_equal [2], yield(unfinished.apply(1)).selected
  end
end
