require "test_helper"

class CurriculumDocumentHelperTest < ActionView::TestCase
  include ApplicationHelper

  test "preserves the spacing of mathematical diagrams and treats their markup as text" do
    diagram = "  12    + 3\n  15    − 3\n   2    < 3\n"
    output = Nokogiri::HTML5.fragment(curriculum_document("```text\n#{diagram}```\n"))
    assert_equal diagram, output.at_css("pre > code").text
  end

  test "maps original M01 documents to their own section without capturing other units" do
    destinations = { course: "#cours", exercises: "#exercices", assessment: "#evaluation" }
    anchors = curriculum_anchors("M01", destinations)
    source = "[Choix enseignants](06_tableau_couverture_et_avis_enseignant.md)"
    html = Nokogiri::HTML5.fragment(curriculum_document(source, anchors: anchors))
    assert_equal "#evaluation", html.at_css("a")["href"]
    assert_equal "Choix enseignants", html.at_css("a").text

    other = curriculum_anchors("M02", destinations)
    assert_equal "#exercices", other["02_exercices.md"]
    assert_nil other["../M01/05_bilan_et_passage_m02.md"]
  end
end
