# frozen_string_literal: true

require "test_helper"

class Meka::PupilCorrectionTest < ActiveSupport::TestCase
  test "a comparison sign or a sound diagram is a meaningful step" do
    ["<", "=", ">", "« ● ● ● ».", "◉ ● / ● ◉"].each do |sign|
      source = { answer: sign, explanation: "Je compare.", steps: ["Je regarde.", sign] }
      assert_equal source[:steps], Meka::PupilCorrection.new(source).display(demonstrated: true)[:steps]
    end
    source = { answer: "", explanation: "", steps: ["Je compare.", "».", "="] }
    assert_equal ["Je compare.", "="], Meka::PupilCorrection.new(source).display(demonstrated: true)[:steps]
  end

  test "directions to a marker are private in all three display fields" do
    source = { answer: "La moitié. Accepter les formulations équivalentes.",
      explanation: "Deux parts égales. Accepter toute écriture équivalente.",
      steps: ["Deux parts égales.", "Vérifier la cohérence avec la réponse attendue (1/2)."] }
    view = Meka::PupilCorrection.new(source)
    assert_equal({ solution: "La moitié.", explanation: "Deux parts égales." }, view.display)
    assert_equal ["Deux parts égales."], view.display(demonstrated: true)[:steps]
    assert_equal 2, source[:steps].size
    assert_includes source[:answer], "Accepter"
  end

  test "restore an unbroken quotation and preserve short mathematical steps" do
    text = "On lit « Le sac est bleu. »."
    source = { answer: "bleu", explanation: text, steps: ["On lit « Le sac est bleu.", "»."] }
    assert_equal [text], Meka::PupilCorrection.new(source).display(demonstrated: true)[:steps]
    maths = { answer: "6", explanation: "On double trois.", steps: ["3", "3+3", "6"] }
    assert_equal maths[:steps], Meka::PupilCorrection.new(maths).display(demonstrated: true)[:steps]
  end
end
