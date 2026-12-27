require "test_helper"

class ReadingSatinTest < ActiveSupport::TestCase
  test "the delivered illustration keeps the four bowl labels and exact grain counts" do
    original = (1..4).map do |count|
      grains = (0...count).map { |i| "M#{30 + i * 10} 57a9 12 28 1 0 18 0a9 12 28 1 0 -18 0Z" }.join(" ")
      %(<svg viewBox="0 0 120 116"><path d="#{MekaV2::ReadingSatin::BOWL_OUTLINE}"/><circle r="44"/><path d="#{grains}"/></svg><text>Bol #{count}</text>)
    end.join
    svg = %(<svg xmlns="http://www.w3.org/2000/svg">#{original}</svg>).freeze

    decorated = Nokogiri::XML(MekaV2::ReadingSatin.render(svg, "R-CE1-T04"))
    assert_equal [1, 2, 3, 4], decorated.xpath("//*[local-name()='svg'][@viewBox='0 0 120 116']").map { |bowl|
      bowl.xpath("./*[@data-satin-asset='graine']").size
    }
    assert_equal %w[1 2 3 4].map { |n| "Bol #{n}" }, decorated.xpath("//*[local-name()='text']").map(&:text)
    assert_equal 2, decorated.xpath("//*[local-name()='defs']/*[local-name()='symbol']").size
    assert_equal svg, MekaV2::ReadingSatin.render(svg, "R-CM2-T03")
  end

  test "the CM1 motifs retain their position and the grid remains an SVG" do
    source = <<~SVG
      <svg xmlns="http://www.w3.org/2000/svg">
        <svg viewBox="0 0 416 218">
          <path d="M3 32H45L38 40Z" transform="translate(24 40)"/>
          <path d="M24 43L7 26L24 4Z" transform="translate(72 40)"/>
          <path d="M0 48H416"/>
        </svg>
      </svg>
    SVG

    decorated = Nokogiri::XML(MekaV2::ReadingSatin.render(source, "R-CM1-T09"))
    motifs = decorated.xpath("//*[local-name()='use']")
    assert_equal %w[voilier-lecture coeur-lecture], motifs.map { |node| node["data-satin-asset"] }
    assert_equal ["translate(24 40)", "translate(72 40)"], motifs.map { |node| node["transform"] }
    assert_equal ["M0 48H416"], decorated.xpath("//*[local-name()='path']").map { |node| node["d"] }
  end
end
