class Ci::Catalog
  SUBJECTS = { "maths" => "Mathématiques", "lecture" => "Lecture", "pensee" => "Pensée critique" }.freeze
  KINDS = { "PRAC" => "Découverte", "IND" => "À toi de jouer", "ASMT" => "Bilan", "RET" => "Petit rappel", "FREE" => "Révision" }.freeze

  def self.units(subject)
    @data ||= {}
    @data.fetch(subject) do
      data = { "maths" => Ci::Maths, "lecture" => Ci::Reading, "pensee" => Ci::CriticalThinking }.fetch(subject).units
      data.each do |unit|
        unit[:skills].each_with_index do |skill, index|
          skill[:code] = "#{unit[:code]}.#{index + 1}"
          skill[:bank] = skill.fetch(:items).group_by { |item| item.fetch(:kind) }
          %w[PRAC IND ASMT RET].each do |role|
            skill[:bank].fetch(role).each_with_index do |item, n|
              item[:code] = "#{skill[:code]}-#{role}-#{n + 1}"
              item[:answer] = item.fetch(:answer).to_s
              item[:options] = item[:options].map(&:to_s) if item[:options]
            end
          end
        end
      end
      @data[subject] = data
    end
  end

  def self.version(code)
    chapter = CiCurriculumImporter::UNITS.find { |entry| entry[:code] == code }.fetch(:chapter)
    CurriculumUnitVersion.joins(notion: { chapter: :grade_level })
      .where(notions: { code: code }, chapters: { code: chapter }, grade_levels: { code: "CI" })
      .select(:id, :title, :version_number, :content_sha256).order(version_number: :desc).first
  end

  def self.public_item(item, turn)
    data = item.slice(:code, :prompt, :audio, :ui, :scene, :options)
    data[:audio_only] = true if item[:ui] == "lecture" && Ci::ReadingState.new(item).audio_only?
    data[:options] = data[:options].shuffle(random: Random.new(turn.to_i(16))) if data[:options]
    data
  end
end
