module MekaV2
  class SatinLibrary
    ROOT = Rails.root.join("vendor", "meka_illustrations")
    FAMILIES = {
      "matieres" => "Matières",
      "portraits" => "Portraits",
      "fruits" => "Fruits & aliments",
      "maison" => "Contenants & maison",
      "ecole" => "École & jeu",
      "nature" => "Nature & mobilier"
    }.freeze
    FIRST_WAVE = { "id" => "vague-1", "label" => "Vague 1 · Socle MEKA" }.freeze

    attr_reader :entries, :sections, :waves

    def self.open
      path = ROOT.join("catalogue.json")
      stat = path.stat
      version = [stat.ino, stat.mtime, stat.size]
      cached = @catalogue
      return cached.last if cached&.first == version

      library = new(JSON.parse(path.read))
      @catalogue = [version, library]
      library
    rescue Errno::ENOENT
      new({})
    end

    def initialize(data)
      @entries = data.fetch("assets", [])
      @by_id = entries.index_by { |entry| entry.fetch("id") }
      @svg_links = entries.filter_map do |entry|
        svg_id = entry["svg_id"]
        [svg_id, { "assets" => [entry.fetch("id")], "preview" => entry.fetch("id") }] if svg_id
      end.to_h.merge(data.fetch("svg_links", {}))
      @svg_ids_by_asset = @svg_links.flat_map do |svg_id, link|
        link.fetch("assets").map { |id| [id, svg_id] }
      end.group_by(&:first).transform_values { |pairs| pairs.map(&:last) }
      @reading_ci = data.fetch("reading_ci", []).group_by { |row| row.fetch("bank") }
        .transform_values { |rows| rows.index_by { |row| row.fetch("tile") } }
      @waves = data.fetch("waves", [FIRST_WAVE])
      @sections = build_sections(waves)
    end

    def size = entries.size
    def asset(id) = @by_id[id]
    def for_svg(id) = asset(@svg_links.dig(id, "preview"))
    def associations_for_svg(id) = @svg_links.dig(id, "assets").to_a.map { |key| @by_id.fetch(key) }
    def portrait_pair_for_svg(id) = @svg_links.dig(id, "layout") == "pair" ? associations_for_svg(id) : []
    def svg_ids(id) = @svg_ids_by_asset.fetch(id, [])

    # A whole-card preview may replace the drawing. A component list keeps
    # the original layout, quantities and labels in the consumer's hands.
    def resolve_svg(id)
      link = @svg_links[id]
      return unless link && link.fetch("complete", true)

      entries = link.fetch("assets").map { |slug| asset(slug) }
      return if entries.empty? || entries.any? { |entry| !entry || !file(entry).file? }

      preview = for_svg(id)
      { layout: link.fetch("layout", preview ? "single" : "components"),
        preview: preview, assets: entries, sequence: link.fetch("sequence", entries.pluck("id")),
        placements: link.fetch("placements", []),
        presentations: entries.to_h { |entry| [entry.fetch("id"), entry.fetch("presentation", "cutout")] } }
    end

    def covered_svg?(id) = resolve_svg(id).present?

    def exercise_artwork(id)
      link = @svg_links[id]
      return unless link && (link["exercise_preview"] || link["placements"].present?)

      resolved = resolve_svg(id)
      return unless resolved

      { preview: (resolved[:preview] if link["exercise_preview"]), placements: resolved.fetch(:placements) }
    end

    def reading_ci(bank, tile)
      # The audio slot can change with option order while the drawing is the same.
      match = @reading_ci.dig(bank, tile.except("slot"))
      return unless match

      entry = match.key?("asset") ? asset(match.fetch("asset")) : for_svg(match.fetch("svg"))
      { entry: entry, direction: match["direction"] } if entry && file(entry).file?
    end

    def search(wave:, family:, query:)
      words = normalized(query).split
      matches = lambda do |id, label = nil|
        entry = @by_id.fetch(id)
        next false if wave.present? && entry.fetch("wave") != wave

        name = normalized([entry.fetch("label"), id.tr("-", " "), label].compact.join(" "))
        words.all? { |word| name.include?(word) }
      end

      sections.filter_map do |section|
        next if family.present? && section.fetch("id") != family

        assets = section.fetch("assets").select(&matches)
        comparisons = section.fetch("comparisons").select do |group|
          group.fetch("items").any? do |item|
            matches.call(item.fetch("id"), [group.fetch("label"), item["label"]].compact.join(" "))
          end
        end
        section.merge("assets" => assets, "comparisons" => comparisons) if assets.any? || comparisons.any?
      end
    end

    def file(entry)
      original = entry.key?("reuse") ? @by_id.fetch(entry.fetch("reuse")) : entry
      ROOT.join(original.fetch("wave"), "#{original.fetch('id')}.png")
    end

    def data_uri(id)
      entry = asset(id)
      path = file(entry) if entry
      "data:image/png;base64,#{Base64.strict_encode64(path.binread)}" if path&.file?
    end

    private

    def normalized(value) = ActiveSupport::Inflector.transliterate(value.to_s).downcase

    def build_sections(waves)
      entries_by_wave = entries.group_by { |entry| entry.fetch("wave") }
      sections = waves.flat_map do |wave|
        wave.fetch("sections") do
          groups = entries_by_wave.fetch(wave.fetch("id"), []).group_by { |entry| entry.fetch("family") }
          FAMILIES.filter_map do |key, label|
            assets = groups.fetch(key, []).pluck("id")
            { "id" => key, "label" => label, "assets" => assets } if assets.any?
          end
        end
      end
      sections.group_by { |section| section.fetch("id") }.values.map do |parts|
        parts.first.merge(
          "assets" => parts.flat_map { |part| part.fetch("assets", []) }.uniq,
          "comparisons" => parts.flat_map { |part| part.fetch("comparisons", []) }
        )
      end
    end
  end
end
