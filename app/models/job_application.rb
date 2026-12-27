class JobApplication < ApplicationRecord
  belongs_to :job_position
  belongs_to :reviewed_by, class_name: "User", optional: true
  validates :status, inclusion: { in: %w[pending reviewing shortlisted accepted rejected] }
  validates :other_grade, :other_subject, length: { maximum: 100 }
  validate on: :create do
    errors.add(:job_position, :invalid) unless job_position&.open?
  end

  def position = job_position&.slug
  def position=(slug)
    self.job_position = JobPosition.advertised.find_by(slug: slug)
  end
  def opening = job_position
  def teacher? = job_position&.requires_teaching_profile?
  def name = [first_name, last_name].join(" ")
  def position_title = job_position.title

  normalizes :email, with: ->(value) { value.strip.downcase }
  normalizes :first_name, :last_name, :experience, with: ->(value) { value.strip }
  normalizes :phone, with: ->(value) { value.gsub(/[\s().-]/, "").sub(/\A00/, "+") }
  normalizes :sectors, :grades, :subjects, with: ->(values) { values.compact_blank.uniq }

  validates :first_name, :last_name, presence: true, length: { maximum: 60 }, on: :create
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, length: { maximum: 254 }
  validates :experience, presence: true, length: { maximum: 2000 }
  validates :phone, format: { with: /\A\+[1-9]\d{7,14}\z/ }, on: :create
  validates :country, inclusion: { in: TeachingCatalog::COUNTRIES.keys }, on: :create
  validate :teaching_profile, on: :create, if: :teacher?

  private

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
