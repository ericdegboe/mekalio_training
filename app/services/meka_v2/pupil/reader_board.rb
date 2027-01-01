require "open3"

module MekaV2
  module Pupil
    class ReaderBoard
      MAX_MOVES = 64
      # These boards have independent drawing controls. They can refresh
      # without replacing the answer form or restarting automatic speech.
      INLINE_UNITS = %w[M-CE1-P02 M-CE2-M08 M-CE2-P09 M-CM1-M05 M-CM1-M07 M-CM1-M08 M-CM1-M11
        M-CM2-C03 M-CM2-G14 M-CM2-M05 M-CM2-M10 M-CM2-M11 M-CM2-M12 M-CM2-M13 M-CM2-M15 M-CM2-M16].freeze
      CACHE = ActiveSupport::Cache::MemoryStore.new(size: 24.megabytes)
      EMPTY = { "drawings" => [], "moves" => [], "visual_data" => [] }.freeze
      OUTSIDE_CAPTION = /\A(?:Modèle|Résultat|Dessin [AB]|Plan [A-D]|Entrée|En (?:haut|bas) · .+)\z/

      def initialize(exercise, theme:, moves: [])
        @exercise, @theme, @moves = exercise, theme, moves
      end

      def self.course(lesson, theme:, constructed: false)
        unit = lesson.curriculum_unit
        route = SealedReader.course_routes(lesson)&.fetch("Cours", nil)
        return EMPTY unless route

        new(nil, theme: theme).send(:sealed_course, lesson, unit, route, constructed)
      end

      def self.example(lesson, index, theme:)
        route = SealedReader.course_routes(lesson)&.fetch("Palier #{index + 1}", nil)
        return EMPTY unless route

        new(nil, theme: theme).send(:sealed_course, lesson, lesson.curriculum_unit, route, false)
      end

      def self.reading_example(lesson, index, theme:)
        code = lesson.curriculum_unit.code
        return EMPTY unless ReadingDocument::CODES.include?(code) || code == "R-CP2-T03"

        cards = lesson.autonomy_contract.fetch("lesson_cards", [])
        position = cards.index { |card| card["slot"] == "example" && card["index"] == index + 1 }
        return EMPTY unless position

        card = cards.fetch(position)
        problem = lesson.worked_examples.fetch(index).fetch("problem")
        return EMPTY unless problem.include?(card.fetch("instruction"))
        if code == "R-CP2-T03"
          path = SealedReader.comic_svg("guided", position)
          return EMPTY unless path

          return new(nil, theme: theme).send(:comic_board, path, card.fetch("support"))
        end
        return EMPTY unless problem.include?(card.fetch("support"))

        EMPTY.merge("document" => ReadingDocument.build(code, card.fetch("data")))
      rescue Sources::Unavailable, Nokogiri::XML::SyntaxError
        EMPTY
      end

      # These public documents are HTML, independent of the drawing service.
      def self.document(exercise)
        code = exercise.curriculum_unit.code
        return unless ReadingDocument::CODES.include?(code) && exercise.template_engine == "read_material"

        document = ReadingDocument.build(code, exercise.payload.dig("steps", 0, "data"))
        EMPTY.merge("document" => document, "reading_alts" => [ReadingDocument.transcript(document)])
      end

      def call
        paper = PaperWork.for(@exercise)
        return EMPTY.merge("statement_only" => true) if paper&.support == :statement
        return EMPTY if paper&.support == :table

        tool = LocalTool.for(@exercise)
        return EMPTY if tool && !tool[:supplementary]

        if @exercise.curriculum_unit.code == "M-CE1-M05"
          return EMPTY if @moves.any? { |move| move.to_s.start_with?("estimation:") }

          # Only the public "avant de mesurer" picture. The two choices
          # are always available through the form, including without JS.
          return sealed_math_or_thinking.slice("drawings", "visual_data").merge("moves" => [])
        end
        return exercise_board if SealedReader.exercise_route(@exercise)
        code = @exercise.curriculum_unit.code
        document = self.class.document(@exercise)
        return document if document
        return EMPTY unless (path = SealedReader.reading_svg(@exercise))

        CACHE.fetch([:reading_region_v3, @exercise.revision, @theme, catalogue_version], expires_in: 30.minutes) do
          if code == "R-CP2-T03"
            comic_board(path, @exercise.payload.dig("source", "support", "text"))
          else
            reading_board(path)
          end
        end
      rescue Sources::Unavailable, Nokogiri::XML::SyntaxError
        EMPTY
      end

      private

      # Strip the preview's instructions and multiple-choice cards. Keep
      # the original tails, speakers, numbers and order of the two stories.
      def comic_board(path, support)
        root = ReadOnlySvg.document(Sources.read(path)).root
        stories = root.element_children.select { |node| node.name == "g" }
        labels = support.split("\n\n")
        return EMPTY unless stories.size == labels.size && stories.size.between?(1, 2)

        drawings = stories.zip(labels).map do |story, label|
          frame = story.element_children.find { |n| n.name == "g" && n["transform"] == "translate(0 69)" }
          return EMPTY unless frame
          text = frame.xpath(".//*[@data-kind='dialogue' or @data-kind='name']").map(&:text)
          return EMPTY unless text.size == 6 && text.all? { |word| label.include?(word) }

          strip = svg_element(root, "svg", "viewBox" => "0 0 900 420")
          story.element_children.select { |n| %w[title line].include?(n["data-kind"]) }.each do |heading|
            title = heading.dup
            title["fill"] = "#f5f5f5" if @theme == "dark"
            strip.add_child(title)
          end
          copy = strip.add_child(frame.dup)
          ComicArtwork.new(strip).apply(copy)
          ReadOnlySvg.image(strip, compact: true)
        end
        EMPTY.merge("drawings" => drawings, "comic" => true, "reading_alts" => labels,
          "includes_reading_text" => true)
      end

      def exercise_board
        board = sealed_math_or_thinking
        return board if board["drawings"].empty? || board["moves"].compact.any?

        task = Task.new(@exercise)
        table = task.support
        if table&.dig("type") == "livraison"
          # Ignore the two decorative icons. A stale reference image must
          # never be paired with a different variant of the parcel.
          label = "Le #{table.fetch('object')} est #{table.fetch('colour')}"
          index = board.fetch("visual_data").index { |figure| figure["label"] == label }
          return EMPTY.merge("parcel" => index && board.fetch("drawings")[index])
        end
        return board unless table&.dig("type") == "tableau"

        if task.table_coverage(table).redundant_workspace?(board)
          return EMPTY.merge("statement_only" => true)
        end

        # In a sorting grid the two renderings show the very same object
        # before and after moving it. The grid itself stays in the table.
        # Repeated images in comparisons or sequences have distinct roles.
        figures = board.fetch("visual_data")
        if @exercise.template_payload&.dig("family") == "misplaced" && table["columns"] == ["Dans la grille", "Couleur", "Matière"] &&
            table.dig("rows", 1, 0) == "Case de départ" && figures.size == 2 &&
            figures.first["label"].present? && figures.first["label"] == figures.last["label"]
          return board.merge("drawings" => board.fetch("drawings").take(1), "visual_data" => figures.take(1), "single_object" => true)
        end
        board
      end

      def reading_board(path)
        source = ReadingSatin.render(Sources.read(path), @exercise.curriculum_unit.code, thumbnails: true)
        root = ReadOnlySvg.document(source).root
        figures = root.element_children.select { |node| node.name == "svg" }
        return EMPTY if figures.empty?

        region = reading_region(root, figures)
        return EMPTY.merge("drawings" => figures.filter_map { |figure| ReadOnlySvg.image(figure, compact: true) }) unless region

        task = Task.new(@exercise)
        labels = region.xpath(".//*[local-name()='text']").filter_map do |node|
          public_text = task.visible_text(node.text)
          node.content = public_text if public_text != node.text
          # Titles outside the coloured cells sit directly on the page.
          node["fill"] = "#f5f5f5" if @theme == "dark" && node.text.match?(OUTSIDE_CAPTION)
          public_text.presence
        end
        support = reading_text_for_comparison(task.support&.fetch("text", nil).to_s)
        EMPTY.merge("drawings" => [ReadOnlySvg.image(region, compact: true)].compact, "reading_alts" => [labels.join(". ")],
          "includes_reading_text" => support.present? && reading_text_for_comparison(labels.join(" ")).include?(support))
      end

      def reading_text_for_comparison(text)
        text.gsub(/(?<!\S)(\d+)\.(?=\s)/, '\1').tr("·", " ").squish
      end

      def reading_region(root, figures)
        first, last = figures.values_at(0, -1)
        before = root.element_children.take_while { |node| node != first }
        frame = before.reverse_each.find do |node|
          node.name == "rect" && node["y"] && node["width"].to_f >= root["viewBox"].to_s.split[2].to_f * 0.8 &&
            node["y"].to_f <= first["y"].to_f &&
            node["y"].to_f + node["height"].to_f >= last["y"].to_f + last["height"].to_f
        end
        return unless frame

        x, y, width, height = %w[x y width height].map { |key| frame[key].to_f }
        region = svg_element(root, "svg", "viewBox" => [x, y, width, height].join(" "),
          "font-family" => "Nunito, Arial, sans-serif")
        root.element_children.select { |node| node.name == "defs" }.each { |node| region.add_child(node.dup) }
        # The encompassing rectangle ends before the response cards and the review controls.
        node = frame.next_element
        while node && node["y"] && node["y"].to_f.between?(y, y + height)
          region.add_child(node.dup)
          node = node.next_element
        end
        if @theme == "dark"
          region.xpath("./*[local-name()='text']").each { |text| text["fill"] = "#f5f5f5" }
          # Number badges and other filled support blocks retain the source ink.
          region.xpath("./*[local-name()='rect']").each { |rectangle| rectangle["fill"] = "#303439" if rectangle["fill"]&.start_with?("#") }
        end
        region
      end

      def sealed_math_or_thinking
        key = [:styled_board_v6, @exercise.revision, @theme, @moves, catalogue_version]
        CACHE.fetch(key, expires_in: 30.minutes, skip_nil: true) do
          unit = @exercise.curriculum_unit
          document = SealedReader.document(unit, theme: @theme)
          route = SealedReader.exercise_route(@exercise)
          project(unit, document, route, display_code(document), artwork(unit, [@exercise]))
        end || EMPTY
      end

      def sealed_course(lesson, unit, route, constructed)
        key = [:pupil_course_v2, lesson.cache_key_with_version, route, @theme, constructed, catalogue_version]
        CACHE.fetch(key, expires_in: 30.minutes, skip_nil: true) do
          exercises = Programme.exercises(unit).select(:id, :code, :provenance)
          project(unit, SealedReader.document(unit, theme: @theme), route, nil, artwork(unit, exercises),
            course: true, constructed: constructed)
        end || EMPTY
      rescue Sources::Unavailable, Nokogiri::XML::SyntaxError
        EMPTY
      end

      def project(unit, document, route, code, art, course: false, constructed: false)
        payload = { document: document, route: route, subject: unit.subject, display_code: code,
          theme: @theme, moves: @moves, artwork: art[:drawings], files: art[:files], course: course, constructed: constructed }
        output, error, status = Open3.capture3("node", Rails.root.join("script/eleve_board.cjs").to_s, stdin_data: payload.to_json)
        unless status.success?
          Rails.logger.warn("Planche élève indisponible · #{route} · #{error.lines.first.to_s.truncate(160)}")
          return
        end
        result = JSON.parse(output)
        # The two CP2 bundle diagrams cycle back to the start on click
        # three. Use the actual sequence of recorded gestures for undo.
        if !course && %w[M-CP2-C02 M-CP2-C03].include?(unit.code) && @moves.any?
          result.fetch("moves").push("Annuler", "Recommencer")
          result.fetch("controls").push({ "history" => "undo" }, { "history" => "restart" })
        end
        if @moves.size >= MAX_MOVES
          result.fetch("moves").each_index do |index|
            result["moves"][index] = nil unless result.dig("controls", index, "history")
          end
        end
        drawings = result.fetch("drawings").filter_map do |figure|
          root = ReadOnlySvg.document(figure.fetch("svg")).root
          inline_artwork(root, result.fetch("images"), art[:files])
          uri = ReadOnlySvg.image(root)
          next unless uri

          visible = root.xpath("//*[local-name()='text']").map { |node| node.text.strip }.to_set
          labels = figure.fetch("labels").select { |_, _, value| visible.include?(value) }
          [uri, figure.except("svg").merge("labels" => labels)]
        end
        result.delete("images")
        result["drawings"], result["visual_data"] = drawings.any? ? drawings.transpose : [[], []]
        result
      rescue Errno::ENOENT, JSON::ParserError
        nil
      end

      def catalogue_version
        %w[catalogue.json pupil_courses.json].filter_map do |file|
          path = SatinLibrary::ROOT.join(file)
          next unless path.file?

          stat = path.stat
          [stat.mtime, stat.size]
        end
      end

      def display_code(document)
        return @exercise.provenance.fetch("reader_card_id") if @exercise.provenance["reader_card_id"]

        unit = @exercise.curriculum_unit
        return @exercise.code unless unit.subject == "MATH" && unit.grade_level.code == "CM1"

        definition = document[/<script id="catalogue" type="application\/json">(.*?)<\/script>/m, 1]
        return @exercise.code unless definition

        item = JSON.parse(definition).fetch("units").flat_map { |row| row.fetch("cases") }
          .find { |entry| entry["id"] == @exercise.code }
        item&.dig("cards", 0, "id") || @exercise.code
      end

      def artwork(unit, exercises)
        drawings = {}
        exercises.each do |exercise|
          drawings.merge!(SealedReader.reader_artwork(exercise)&.fetch(:drawings) || {})
        end
        if @exercise.nil?
          ArtDirection.course(unit.code).each do |signature, plans|
            drawings[signature] = { placements: plans }
          end
        end
        placements = ArtDirection.available(ArtDirection.sealed(unit))
        drawings["pupil-objects"] = { placements: placements } if placements.any?
        library = SatinLibrary.open
        files = {}
        urls = Hash.new do |items, id|
          entry = library.asset(id)
          if entry && (path = library.file(entry)).file?
            url = "/visuels/#{id}"
            files[url] = path.to_s
            items[id] = url
          end
        end
        output = drawings.transform_values do |drawing|
          { preview: urls[drawing[:preview]], placements: drawing[:placements].filter_map do |plan|
            url = urls[plan.fetch("asset")]
            plan.except("asset").merge("url" => url) if url
          end }
        end
        { drawings: output, files: files }
      end

      def inline_artwork(svg, pictures, files)
        definitions = {}
        svg.xpath(".//*[local-name()='image' and starts-with(@href, '/visuels/')]").each do |image|
          url = image["href"]
          picture = pictures[url]
          unless picture && files.key?(url)
            image.remove
            next
          end

          aspect = image["preserveAspectRatio"].presence || "xMidYMid meet"
          symbol = definitions[[url, aspect]] ||= begin
            width, height = picture.values_at("width", "height").map(&:to_i)
            node = svg_element(svg, "symbol", "id" => "pupil-satin-#{definitions.size + 1}",
              "viewBox" => "0 0 #{width} #{height}", "preserveAspectRatio" => aspect)
            node.add_child(svg_element(svg, "image", "width" => width, "height" => height, "href" => picture.fetch("png")))
            node
          end
          attributes = image.attribute_nodes.to_h { |attribute| [attribute.name, attribute.value] }
          image.replace(svg_element(svg, "use", attributes.except("preserveAspectRatio").merge("href" => "##{symbol['id']}")))
        end
        return if definitions.empty?

        node = svg_element(svg, "defs", {})
        definitions.each_value { |symbol| node.add_child(symbol) }
        svg.prepend_child(node)
      end

      def svg_element(svg, name, attributes)
        node = Nokogiri::XML::Node.new(name, svg.document)
        node.namespace = svg.namespace
        attributes.each { |key, value| node[key] = value.to_s }
        node
      end
    end
  end
end
