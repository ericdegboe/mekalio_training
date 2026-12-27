# bin/rails runner script/v2_verify_atlas.rb
# Compare the SVG primitives with the CI studios offline, without a database.
require "open3"

module AtlasCheck
  module_function

  def primitives(svg)
    root = Nokogiri::XML(svg, &:strict).root
    raise "Cadre de lecture incorrect" unless root["viewBox"] == "0 0 240 200"
    root.element_children.map do |node|
      kind, coordinates = case node.name
      when "rect" then ["round", %w[x y width height rx]]
      when "ellipse" then ["ellipse", %w[cx cy rx ry]]
      when "polygon" then ["polygon", nil]
      when "polyline" then ["line", nil]
      when "line" then ["line", %w[x1 y1 x2 y2]]
      else raise "Tracé inattendu · #{node.name}"
      end
      values = coordinates ? coordinates.map { |key| node[key] } : node["points"].split
      colors = %w[fill stroke].map { |key| node[key] == "none" ? nil : node[key] }
      [kind, *colors, Float(node["stroke-width"]), values.map { |v| Float(v) }]
    end
  end

  def run!
    source = MekaV2::Sources
    source.verify!("READ")
    root = source.catalogue("READ")
    atlases = %w[6 7].to_h do |lot|
      bank = source.json(root.join("shared/ci_#{lot}/rendering.json"))
      ["READ-CI-#{lot}-RENDERING", bank.slice("drawing", "atlas")]
    end
    cards = source.unit_folders("READ").flat_map do |folder|
      review = source.json(folder.join("review.json"))
      lot = review.fetch("lot").last
      review.fetch("references").flat_map do |ref|
        next [] unless ref["scenes"]
        code = ref.fetch("reference_id")
        ref.fetch("scenes").values.flatten.map { |tile| [lot, code, tile] }
      end
    end
    input = cards.map do |lot, _, tile|
      { subject: "READ", bank: "READ-CI-#{lot}-RENDERING", tiles: [tile] }
    end
    result, error, status = Open3.capture3("node", Rails.root.join("script/v2_render_materials.mjs").to_s,
      stdin_data: JSON.generate(materials: input, atlases: atlases))
    raise error unless status.success?
    drawings = JSON.parse(result)
    tiles = cards.zip(drawings).map { |card, data| [*card, primitives(data.fetch("tiles").sole)] }
    raise "Couverture des vignettes incorrecte" unless tiles.size == 248 && tiles.pluck(1).uniq.size == 54
    program = <<~'JS'
      const fs = require("node:fs")
      const assert = require("node:assert/strict")
      const root = process.argv[1]
      const draw = {6: require(root + "/tools/meaning_studio.cjs").draw, 7: require(root + "/tools/story_studio.cjs").paint}
      const atlases = {6: require(root + "/shared/ci_6/rendering.json"), 7: require(root + "/shared/ci_7/rendering.json")}
      for (const [lot, code, tile, actual] of JSON.parse(fs.readFileSync(0, "utf8"))) {
        const expected = draw[lot](tile, atlases[lot])
        assert.deepEqual(actual, expected, code + " · " + tile.kind)
      }
    JS
    _, err, status = Open3.capture3("node", "-e", program, root.to_s, stdin_data: JSON.generate(tiles))
    raise err unless status.success?
    puts "#{tiles.size} vignettes · #{tiles.sum { |row| row.last.size }} tracés identiques aux atlas CI-6 et CI-7"
  end
end

AtlasCheck.run!
