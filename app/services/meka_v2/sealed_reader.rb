module MekaV2
  # The catalogue owns the illustrations and interactions. The adapter only
  # embeds a reader, selects its existing route and removes its navigation.
  module SealedReader
    module_function

    def available?(unit)
      unit && !unit.code.include?("-CI-") && %w[MATH CT].include?(unit.subject)
    end

    def document(unit, theme: "light", exercise: nil)
      folder = Sources.catalogue(unit.subject, unit.grade_level.code)
      html = unit.subject == "CT" ? Sources.ce2_reader("apercu.html") : Sources.read(folder.join("index.html"))
      html.force_encoding(Encoding::UTF_8)
      satin = reader_artwork(exercise)
      adapter = reader_adapter(satin)
      style = Rails.root.join("app/assets/stylesheets/meka_reader_frame.css").read
      raise Sources::Unavailable, "Lecteur incomplet" unless html.include?("</body>") && html.include?("</head>")

      script_hash = Digest::SHA256.base64digest(adapter)
      html.sub(/<head>.*?<\/head>/m) do |head|
        policy = /(<meta\b[^>]*http-equiv=["']Content-Security-Policy["'][^>]*script-src)([^>]*>)/i
        raise Sources::Unavailable, "Politique du lecteur absente" unless head.match?(policy)

        head = head.sub(policy) { "#{Regexp.last_match(1)} 'sha256-#{script_hash}'#{Regexp.last_match(2)}" }
        if satin
          # The response policy still blocks remote images and all frame requests.
          head = head.sub(/<meta\b[^>]*http-equiv=["']Content-Security-Policy["'][^>]*>/i) do |meta|
            meta.sub(/\bcontent=(["'])(.*?)\1/i) do
              quote = Regexp.last_match(1)
              directives = Regexp.last_match(2).split(";").map(&:strip)
              directives.reject! { |directive| directive.start_with?("img-src ") }
              "content=#{quote}#{(directives << 'img-src data:').join('; ')}#{quote}"
            end
          end
        end
        # Use the manuscript palettes with the parent document's preference.
        head = head.gsub(/(<style>.*?<\/style>)/m) do |stylesheet|
          stylesheet.gsub(/@media\s*\(\s*prefers-color-scheme:\s*(dark|light)\s*\)/) do
            Regexp.last_match(1) == theme ? "@media all" : "@media not all"
          end
        end
        head.sub("</head>") { "<style>#{style}</style><script>#{adapter}</script></head>" }
      end
    end

    def course_routes(lesson)
      unit = lesson.curriculum_unit
      return unless available?(unit)

      native = lesson.autonomy_contract.fetch("native_course")
      if unit.subject == "CT"
        routes = { "Cours" => "#{unit.code}-cours" }
        native.fetch("steps").each_index { |i| routes["Palier #{i + 1}"] = "#{unit.code}-palier-#{i + 1}" }
        native.fetch("examples").each_index { |i| routes["Exemple #{i + 1}"] = "#{unit.code}-exemple-#{i + 1}" }
      else
        routes = { "Cours" => "#{unit.code}/course/1/1" }
        native.fetch("levels").each_index { |i| routes["Palier #{i + 1}"] = "#{unit.code}/steps/#{i + 1}/1" }
      end
      routes
    end

    def exercise_route(exercise)
      return unless exercise.provenance["sealed_reader_route"]

      exercise.provenance.fetch("sealed_reader_route")
    end

    def reader_artwork(exercise)
      return unless exercise && (route = exercise_route(exercise))

      inventory = SvgLibrary.open
      return unless inventory

      library = SatinLibrary.open
      drawings = inventory.asset_ids_for(exercise.code).filter_map do |id|
        artwork = library.exercise_artwork(id)
        next unless artwork

        [id, { preview: artwork[:preview]&.fetch("id"), placements: artwork.fetch(:placements) }]
      end.to_h
      { route: route, drawings: drawings } if drawings.any?
    end

    def reader_adapter(satin)
      directory = Rails.root.join("app/javascript/meka_renderers")
      adapter = directory.join("reader_frame.js").read
      return adapter unless satin

      config = ERB::Util.json_escape(satin.to_json)
      signature = directory.join("svg_signature.js").read.sub("export function", "function")
      renderer = directory.join("satin_svg.js").read.lines.drop(1).join.sub("export function", "function")
      "(() => {\n#{signature}\n#{renderer}\nconst satin = #{config};\n#{adapter}\n})();"
    end

    def reading_unit_cards(unit)
      return {} unless unit.subject == "READ" && unit.code.start_with?("R-CP2-")

      folder = Sources.catalogue("READ")
      pattern = %r{\Ashared/cp2_7/previews/#{Regexp.escape(unit.code)}-([a-z]+)\.svg\z}
      Sources.members(folder).keys.grep(pattern).to_h do |name|
        [pattern.match(name)[1], folder.join(name)]
      end
    end

    def reading_svg(exercise)
      return unless exercise.template_engine == "read_material" &&
        exercise.version_number == Sources.sealed_version(exercise.provenance["lot"], exercise.curriculum_unit&.code)

      blind_id = exercise.provenance["blind_id"]
      return unless blind_id&.match?(/\Acard_[a-f0-9]+\z/) && exercise.curriculum_unit &&
        !exercise.curriculum_unit.code.include?("-CI-")

      folder = Sources.catalogue("READ")
      if exercise.curriculum_unit.code == "R-CP2-T03"
        # public_NN follows the sealed blind-card order, not exercise/seed
        # order. Do not use a nearby board when a revision has changed.
        cards = Sources.json(Sources.units("READ", "CP2").join("R-CP2-T03/public.json")).fetch("cards")
        index = cards.index { |card| card["blind_id"] == blind_id }
        return unless index && cards[index]["support"] == exercise.payload.dig("source", "support", "text")

        return comic_svg("public", index)
      end
      lot = exercise.provenance.fetch("lot").delete_prefix("2C-").tr(".-", "_").downcase
      files = Sources.members(folder).keys.grep(%r{\Ashared/[^/]+/previews/#{Regexp.escape(blind_id)}\.svg\z})
      name = files.find { |path| path.start_with?("shared/#{lot}/") } || files.first
      folder.join(name) if name
    end

    def comic_svg(series, index)
      return unless %w[public guided].include?(series) && index.is_a?(Integer) && index >= 0

      folder = Sources.catalogue("READ")
      name = format("shared/cp2_6/boards/%s_%02d.svg", series, index + 1)
      folder.join(name) if Sources.members(folder).key?(name)
    end
  end
end
