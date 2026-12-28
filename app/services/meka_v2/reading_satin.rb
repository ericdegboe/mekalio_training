module MekaV2
  # Decorate the delivered illustration while leaving the signed preview on disk.
  module ReadingSatin
    BOWLS = "R-CE1-T04"
    MODELS = %w[R-CM1-T05 R-CM1-T09].freeze
    BOWL_OUTLINE = "M8 57a52 52 0 1 0 104 0a52 52 0 1 0 -104 0Z"
    MOTIFS = {
      "M3 24Q17 5 35 19" => "poisson",
      "M24 2L28 11L37 6" => "soleil",
      "M7 40Q1 8 43 4" => "feuille",
      "M18 13C13 0 35 0" => "fleur",
      "M29 3C2 0 0 43" => "lune",
      "M24 3L30 17L45 18" => "etoile",
      "M3 32H45" => "voilier-lecture",
      "M24 43L7 26" => "coeur-lecture"
    }.freeze

    module_function

    def render(source, unit_code, thumbnails: false)
      return source unless unit_code == BOWLS || MODELS.include?(unit_code)

      document = Nokogiri::XML(source) { |config| config.strict.nonet }
      png = Hash.new { |cache, id| cache[id] = thumbnails ? thumbnail(id) : SatinLibrary.open.data_uri(id) }
      modified = if unit_code == BOWLS
        document.xpath("//*[local-name()='svg' and @viewBox='0 0 120 116']").count do |bowl|
          render_bowl(bowl, png)
        end
      else
        document.xpath("//*[local-name()='svg' and @viewBox='0 0 416 218']/*[local-name()='path']").count do |motif|
          render_motif(motif, png)
        end
      end
      return source if modified.zero?

      definitions = element(document.root, "defs", {})
      png.each do |id, url|
        next unless url

        symbol = element(document.root, "symbol", { "id" => symbol_id(id), "viewBox" => "0 0 100 100" })
        symbol.add_child(element(document.root, "image", { "href" => url, "width" => 100, "height" => 100,
          "preserveAspectRatio" => "xMidYMid meet" }))
        definitions.add_child(symbol)
      end
      document.root.prepend_child(definitions)
      document.to_xml
    end

    def thumbnail(id)
      path = Rails.root.join("app/assets/images/eleve/lecture/#{id}.png")
      "data:image/png;base64,#{Base64.strict_encode64(path.binread)}" if path.file?
    end

    def render_bowl(bowl, png)
      outline, rim, grains = bowl.element_children
      return false unless outline&.[]("d") == BOWL_OUTLINE && rim&.name == "circle" && grains&.name == "path"
      return false unless png["bol-noix-vide"] && png["graine"]

      positions = grains["d"].scan(/M(\d+) (\d+)a9 12 28 1 0 18 0a9 12 28 1 0 -18 0Z/)
      return false unless positions.map { |x, y| "M#{x} #{y}a9 12 28 1 0 18 0a9 12 28 1 0 -18 0Z" }.join(" ") == grains["d"] && positions.any?

      outline.replace(image(outline, "bol-noix-vide", -2, -8, 124, 112))
      rim.remove
      positions.each do |x, y|
        left = 60 + (x.to_i + 9 - 60) * 0.74 - 13
        top = 35 + (y.to_i - 57) * 0.46 - 9
        grains.add_previous_sibling(image(grains, "graine", left, top, 26, 20))
      end
      grains.remove
      true
    end

    def render_motif(motif, png)
      return false unless motif["transform"]&.match?(/\Atranslate\(\d+ \d+\)\z/)

      id = MOTIFS.find { |prefix, _| motif["d"].to_s.start_with?(prefix) }&.last
      return false unless id && png[id]

      drawing = image(motif, id, -2, -2, 52, 52)
      drawing["transform"] = motif["transform"]
      motif.replace(drawing)
      true
    end

    def symbol_id(id) = "meka-lecture-#{id}"

    def image(node, id, x, y, width, height)
      element(node, "use", { "href" => "##{symbol_id(id)}", "data-satin-asset" => id, "x" => x, "y" => y,
        "width" => width, "height" => height })
    end

    def element(reference, name, attributes)
      node = Nokogiri::XML::Node.new(name, reference.document)
      node.namespace = reference.namespace
      attributes.each { |key, value| node[key] = value.to_s }
      node
    end
  end
end
