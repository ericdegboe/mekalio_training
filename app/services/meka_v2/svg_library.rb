module MekaV2
  class SvgLibrary
    ROOT = Rails.root.join("storage", "svg_library", Rails.env)
    FORMAT = 2
    PER_PAGE = 32
    ID = /\A[0-9a-f]{64}\z/
    CATEGORIES = {
      "objets" => "Objets & personnages",
      "schemas" => "Schémas & géométrie",
      "icones-hors-pack" => "Icônes hors pack"
    }.freeze

    attr_reader :data

    def self.exercises
      imported = ImportBatch.where(status: "completed").select(Arel.sql("split_part(bundle_name, '/', 3)"))
      units = Curriculum.active.where(curriculum_trees: { tree_sha256: Sources::TREES.values }).where(code: imported)
      Exercise.where(curriculum_unit_id: units.select(:id), role: "LEARNING").where.not(lesson_id: nil)
    end

    def self.catalogue_stamp
      [exercises, Lesson.where(id: exercises.select(:lesson_id)), VariableBank.where(subject: Sources::NAMES.keys)].map do |scope|
        scope.pick(Arel.sql("count(*)"), Arel.sql("max(id)"), Arel.sql("max(updated_at)"))
      end.as_json
    end

    def self.open
      path = ROOT.join("index.json")
      stat = path.stat
      version = [stat.ino, stat.mtime, stat.size]
      cached = @index
      return cached.last if cached&.first == version

      data = JSON.parse(path.read)
      return unless data["format"] == FORMAT

      catalogue = new(data)
      @index = [version, catalogue]
      catalogue
    rescue Errno::ENOENT, JSON::ParserError, KeyError
      nil
    end

    def initialize(data)
      @data = data
      @assets = data.fetch("assets").index_by { |entry| entry.fetch("id") }
      totals = @assets.values.map { |entry| entry.fetch("category") }.tally
      @category_counts = CATEGORIES.keys.index_with { |category| totals.fetch(category, 0) }.freeze
      @references = data.fetch("exercises")
      @search = @references.transform_values { |ref| normalized(ref.values_at("code", "title").join(" ")) }
      @source_ids_by_code = Hash.new { |items, code| items[code] = [] }
      @asset_ids_by_code = Hash.new { |items, code| items[code] = [] }
      @assets.each_value do |entry|
        entry.fetch("exercises").each do |id|
          code = @references.fetch(id.to_s).fetch("code")
          @asset_ids_by_code[code] << entry.fetch("id")
          @source_ids_by_code[code] << entry.fetch("id") if entry.fetch("category") == "objets"
        end
      end
    end

    def current? = data.fetch("stamp") == self.class.catalogue_stamp
    def asset(id) = @assets[id]
    def exercise_count = @references.size
    def size = @assets.size
    def file(id) = ROOT.join("assets", "#{id}.svg")
    attr_reader :category_counts
    def standard_ui_count = data.fetch("excluded").fetch("standard_ui").values.sum
    def review_preview_count = data.fetch("excluded").fetch("review_previews")

    def object_ids
      @assets.values.select { |entry| entry.fetch("category") == "objets" }.pluck("id")
    end

    def object_ids_for(code) = @source_ids_by_code.fetch(code, [])
    def asset_ids_for(code) = @asset_ids_by_code.fetch(code, [])

    def search(grade:, subject:, query:, exercise:, category:)
      words = normalized(query).split
      @assets.values.filter_map do |entry|
        next if category.present? && entry.fetch("category") != category

        matching = entry.fetch("exercises").select do |id|
          row = @references.fetch(id.to_s)
          (grade.blank? || row.fetch("grade") == grade) &&
            (subject.blank? || row.fetch("subject") == subject) &&
            (exercise.blank? || row.fetch("code").casecmp?(exercise))
        end
        next if matching.empty?

        label = normalized(entry.fetch("label"))
        next unless words.empty? || matching.any? { |id| words.all? { |word| label.include?(word) || @search.fetch(id.to_s).include?(word) } }

        [entry, matching.size]
      end
    end

    def references(entry)
      entry.fetch("exercises").map { |id| @references.fetch(id.to_s).merge("id" => id) }
    end

    private

    def normalized(value) = ActiveSupport::Inflector.transliterate(value.to_s).downcase
  end
end
