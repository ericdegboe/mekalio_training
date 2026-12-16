class ExpertApplication < ApplicationRecord
  Position = Data.define(:title, :summary, :region, :language, :work_schedule)
  POSITIONS = {
    "enseignant" => Position.new(
      title: "Enseignant du primaire",
      summary: "Évaluez les explications de l’IA et proposez des pistes pour guider les élèves.",
      region: "Afrique de l’Ouest", language: "Français", work_schedule: "Temps partiel"
    ),
    "annotateur" => Position.new(
      title: "Annotateur de données",
      summary: "Classez et vérifiez les données utilisées pour entraîner nos modèles.",
      region: "Afrique de l’Ouest", language: "Français", work_schedule: "Temps partiel"
    )
  }.freeze

  normalizes :email, with: ->(value) { value.strip.downcase }
  normalizes :first_name, :last_name, :experience, with: ->(value) { value.strip }
  normalizes :phone, with: ->(value) { value.gsub(/[\s().-]/, "").sub(/\A00/, "+") }
  normalizes :sectors, :grades, :subjects, with: ->(values) { values.compact_blank.uniq }

  before_validation :set_full_name, on: :create
  validates :first_name, :last_name, presence: true, length: { maximum: 60 }, on: :create
  validates :name, length: { maximum: 120 }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, length: { maximum: 254 }
  validates :experience, presence: true, length: { maximum: 2000 }
  validates :phone, format: { with: /\A\+[1-9]\d{7,14}\z/ }, on: :create
  validates :country, inclusion: { in: TeachingCatalog::COUNTRIES.keys }, on: :create
  validates :position, inclusion: { in: POSITIONS.keys }
  validate :teaching_profile, on: :create, if: :teacher?

  def teacher?
    position == "enseignant"
  end

  def opening
    POSITIONS.fetch(position)
  end

  def position_title
    opening.title
  end

  private

  def set_full_name
    self.name = [ first_name, last_name ].compact_blank.join(" ")
  end

  def teaching_profile
    errors.add(:sectors, :invalid) if sectors.empty? || (sectors - TeachingCatalog::SECTORS).any?
    if subjects.empty? || (subjects - TeachingCatalog.subjects_for(country)).any?
      errors.add(:subjects, :invalid)
    end
    if grades.empty? || (grades - TeachingCatalog.grades_for(country)).any?
      errors.add(:grades, :invalid)
    end
  end
end
