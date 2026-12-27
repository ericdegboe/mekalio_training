module MekaV2
  class Banks
    PRESETS = { "length" => %w[mm cm dm m], "area" => %w[cm² dm² m²],
      "mass" => %w[g kg], "volume" => %w[mL cL L], "currency" => %w[FCFA] }.freeze

    def initialize(subject, grades)
      @subject, @grades = subject, grades
      @folder = Sources.catalogue(subject)
    end

    def import!
      case @subject
      when "MATH"
        lexical!
        PRESETS.each do |dimension, choices|
          bank!("units-#{dimension}", "unit_preset", nil,
            { "schema" => "meka.unit-preset/1", "dimension" => dimension, "choices" => choices })
        end
      when "READ"
        files = [@folder.join("shared/lexicon.json")] +
          Sources.members(@folder).keys.grep(%r{\Ashared/(?:ci|cp2|ce1|ce2|cm1|cm2)(?:_[^/]+)?/(?:lexicon|material|rendering|words|lines|figures|scripts)\.json\z}).map { |name| @folder.join(name) }
        files.each do |path|
          name = path.relative_path_from(@folder).to_s
          kind = case path.basename.to_s
          when "figures.json", "rendering.json" then "visual_atlas"
          when "lexicon.json" then "lexical_pool"
          when "words.json" then "phonology_bank"
          else name.match?(%r{/ci_[45]/}) ? "phonology_bank" : "story_material"
          end
          grade = name[%r{\Ashared/(ci|cp2|ce1|ce2|cm1|cm2)(?:_|/)}, 1]&.upcase
          next if grade && !@grades.key?(grade)
          bank!(name, kind, grade, Sources.json(path))
        end
      when "CT"
        lexical!
      end
      VariableBank.where(subject: @subject).order(:code).to_a
    end

    private

    def lexical!
      return if VariableBank.exists?(code: "#{@subject}-LEXICON")
      data = Sources.json(@folder.join("lexicon.json"))
      data.fetch("entries").each_with_index do |word, i|
        row = LexicalEntry.where(category: word.fetch("category"), language: "fr")
          .where("lower(singular) = lower(?)", word.fetch("singular")).first_or_initialize
        if row.new_record?
          row.assign_attributes(word.except("id"))
          row.gender = "n" if row.gender == "u"
          row.subject_scopes = []
        end
        row.subject_scopes |= [@subject]
        row.metadata = row.metadata.merge(@subject => { "id" => word.fetch("id"), "position" => i })
        row.save! if row.changed?
      end
      bank!("lexicon.json", "lexical_pool", nil, data)
    end

    def bank!(name, kind, grade, data)
      code = @subject + "-" + name.delete_prefix("shared/").delete_suffix(".json").tr("_/", "--").upcase
      VariableBank.find_or_create_by!(code: code) do |row|
        row.assign_attributes(subject: @subject, kind: kind, grade_level: @grades[grade], tags: [kind],
          schema_version: data.fetch("schema"), entries: data,
          constraints: { "source" => name }, defaults: {})
      end
    end
  end
end
