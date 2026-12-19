# frozen_string_literal: true

require "test_helper"
require "active_support/testing/constant_stubbing"

class Ci::PrimaryChoiceTest < ActiveSupport::TestCase
  include ActiveSupport::Testing::ConstantStubbing

  Pupil = Struct.new(:id, :progress) do
    def with_lock = yield
    def update!(progress:) = self.progress = JSON.parse(JSON.generate(progress))
  end

  setup do
    bank = Meka::Examples.bank
    @record = bank.find { |card| card.primary_field[:type] == "choix" }.record.deep_dup
    @field = @record[:interaction][:fields].first
    @control = @record[:correction][:controls].first
    @right = @control.fetch(:reference)
    @field[:options] = [@right] + (@field.fetch(:options) - [@right])
    @order = bank.find { |card| card.primary_field[:type] == "ordre" }
  end

  test "a native correct-first QCM varies its display and still grades labels after retry and reload" do
    options = @field.fetch(:options)
    assert_equal @right, options.first
    with_card do
      positions = (1..16).map do |id|
        pupil = profile(id)
        original = service(pupil).current
        assert_equal original, service(pupil).current
        shown = original.dig(:interaction, :fields, 0, :options)
        assert_equal options.sort, shown.sort
        wrong = answer(pupil, original, @field[:id] => options.last)
        assert_equal "incorrect", wrong[:status]
        assert_equal original[:interaction], wrong[:interaction]
        assert_equal wrong, service(pupil).current
        done = answer(pupil, wrong, @field[:id] => @right)
        assert_equal "correct", done[:status]
        assert_equal original[:interaction], done[:interaction]
        assert_equal done, service(pupil).current
        shown.index(@right)
      end
      assert_operator positions.uniq.size, :>, 1
    end
  end

  test "independent choices preserve adjacent indexed and explicitly numbered fields" do
    numbered = ["1) Awa", "2) Sali", "3) Ida"]
    @record[:interaction][:fields].concat([
      @order.primary_field, @field.merge(id: "other"), @field.merge(id: "numbered", options: numbered)
    ])
    order_control = @order.correction.fetch(:controls).first
    @record[:correction][:controls].concat([
      order_control, @control.merge(field: "other"), @control.merge(field: "numbered", reference: numbered.last)
    ])
    with_card do
      pairs = (1..16).map do |id|
        pupil = profile(id)
        state = service(pupil).current
        fields = state.dig(:interaction, :fields)
        assert_equal @record[:interaction][:fields].pluck(:id), fields.pluck(:id)
        assert_equal @order.primary_field, fields[1]
        assert_equal numbered, fields.last[:options]
        inputs = { @field[:id] => @right, "other" => @right, "numbered" => numbered.last,
                   order_control[:field] => order_control[:reference] }
        done = answer(pupil, state, inputs)
        assert_equal "correct", done[:status]
        assert_equal state[:interaction], service(pupil).current[:interaction]
        fields.values_at(0, 2).pluck(:options)
      end
      assert pairs.any? { |left, right| left != right }
      assert_operator pairs.map(&:last).uniq.size, :>, 1
    end
  end

  private

  def with_card(&block)
    cards = [Meka::Exercise.from_record(@record)].freeze
    examples = Class.new(Meka::Examples)
    examples.define_singleton_method(:bank) { cards }
    stub_const(Meka, :Examples, examples, &block)
  end

  def profile(id) = Pupil.new(id, { "primary" => { "unlocked" => "CM2" } })
  def service(pupil) = Ci::PrimaryPractice.new(pupil, Meka::Examples::UNIT)

  def answer(pupil, state, fields)
    service(pupil).submit(turn: state[:turn], command: "answer", answer: { "fields" => fields })
  end
end
