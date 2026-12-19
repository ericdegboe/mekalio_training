# frozen_string_literal: true

require "test_helper"

class Meka::DocumentTest < ActiveSupport::TestCase
  test "native examples compile, round-trip and never implicitly serialize" do
    bank = Meka::Examples.bank
    assert_includes 10..15, bank.size
    assert_equal bank.size, bank.map(&:code).uniq.size
    bank.each do |entry|
      assert entry.document?
      assert entry.practice?
      assert entry.frozen?
      assert_equal "meka.exercise/2",entry.record[:schema]
      copy = Meka::Exercise.from_record(JSON.parse(JSON.generate(entry.record)))
      assert_equal entry.record,copy.record
      assert_equal entry.revision,copy.revision
      assert_equal entry.public_step,copy.public_step
      assert_raises(ArgumentError) { JSON.generate(entry) }
      assert_raises(ArgumentError) { entry.as_json }
      assert_raises(TypeError) { entry.dup }
      assert_raises(FrozenError) { entry.primary_field[:label].replace("mutation") }
      assert_match(/\A[0-9a-f]{64}\z/,entry.revision)
      refute_match(/"(?:correction|source|controls|formula|reference|parameters|expected|printed|steps|explanation|model|answer|evidence|pedagogy)":/,entry.public_step.to_json)
      assert_raises(ArgumentError) { Meka::Exercise.from_record(entry.record.merge(role: "HOMEWORK")) }
      assert_raises(ArgumentError) { Meka::Exercise.from_record(entry.record.merge(role: "ASMT")) }
    end
  end

  test "the role cannot diverge from the catalogue source code" do
    entry = Meka::Catalogue.each.find { |x| !x.practice? }
    assert_raises(ArgumentError) { Meka::Exercise.from_record(entry.record.merge(role: "PRAC")) }
    assert_raises(ArgumentError) { Meka::Exercise.from_record(entry.record.merge(interaction: entry.primary_field)) }
    assert_raises(ArgumentError) { Meka::Exercise.from_record(entry.record.merge(schema: "meka.exercise/1")) }
  end

  test "CI imports cannot smuggle a private field into the visible animation" do
    record = Meka::CiAdapter.each.first.record.deep_dup
    record[:steps].first[:visual][:expected] = 17
    assert_raises(ArgumentError) { Meka::Exercise.from_record(record) }
    record[:steps].first[:visual].delete(:expected)
    record[:steps].first[:visual][:props] = [{ answer: "masqué" }]
    assert_raises(ArgumentError) { Meka::Exercise.from_record(record) }
  end

  test "the standalone view and worksheet show one safe, identical support" do
    Meka::Examples.bank.select { |item| item.source[:support] }.each do |entry|
      support = entry.source[:support]
      key = support[:id]
      sheet = Meka::Worksheet.new(document: entry.source[:document],page: entry.source.dig(:origin,:page),
        supports: {key=>support},questions: [{id: entry.code,requires: [],supports: [key],exercise: entry}])
      assert_equal "meka.worksheet/2",sheet.record[:schema]
      assert_equal entry.public_step,sheet.public_question(entry.code)
      copy = Meka::Worksheet.from_record(JSON.parse(JSON.generate(sheet.record)))
      assert_equal sheet.record,copy.record
      assert_equal sheet.revision,copy.revision
      assert_equal sheet.public_question(entry.code),copy.public_question(entry.code)
      assert_raises(ArgumentError) { JSON.generate(sheet) }
      assert_equal [key],copy.public_question(entry.code)[:supports].pluck(:id)
      assert_empty copy.public_question(entry.code)[:supports].first.keys & %i[zone locator pdf_page answer expected]
    end
  end

  test "document accepts only references pinned to the actual local parent" do
    parent,child = Meka::Examples.bank.first(2)
    record = child.record.deep_dup
    record[:source][:origin][:page] = parent.source.dig(:origin,:page)
    record[:source][:requires] = [parent.code]
    record[:source][:required_revisions] = { parent.code => parent.revision }
    build = lambda do
      Meka::Worksheet.new(document: parent.source[:document], page: 1, supports: {}, questions: [
        {id: parent.code, requires: [],supports: [],exercise: parent},
        {id: child.code, requires: [parent.code],supports: [],exercise: Meka::Exercise.from_record(record)}
      ])
    end
    sheet = build.call
    assert_equal 2,sheet.questions.length
    record[:source][:required_revisions][parent.code] = "0"*64
    assert_raises(ArgumentError) { build.call }
    record[:source][:required_revisions][parent.code] = parent.revision
    record[:correction][:controls].first.delete(:reference)
    assert_raises(ArgumentError) { build.call }
  end

  test "changing a private datum cannot change or invalidate another visible object" do
    entry = Meka::Examples.bank.first
    record = entry.record.deep_dup
    record[:correction][:explanation] = "Nouvelle note privée"
    copy = Meka::Exercise.from_record(record)
    refute_equal entry.revision,copy.revision
    assert_equal entry.public_step.except(:revision),copy.public_step.except(:revision)
    record[:interaction][:fields].first[:label] = {solution: "privé"}
    assert_raises(ArgumentError) { Meka::Exercise.from_record(record) }
  end
end
