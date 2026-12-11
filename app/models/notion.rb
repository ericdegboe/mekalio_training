class Notion < ApplicationRecord
  belongs_to :chapter
  delegate :grade_level, :subject, to: :chapter

  has_many :curriculum_unit_versions, dependent: :restrict_with_error
  has_many :exercises, -> { order(:split, :code) }, dependent: :destroy
  has_many :simulated_dialogues, -> { order(:code) }, dependent: :destroy
  has_many :dataset_versions, -> { order(frozen_at: :desc, id: :desc) }, dependent: :destroy
  has_many :training_runs, -> { order(started_at: :desc, id: :desc) }, dependent: :destroy
  has_many :model_versions, -> { order(strict_pass_rate: :desc, id: :desc) }, dependent: :destroy
  has_many :blind_duels, -> { order(conducted_at: :desc, id: :desc) }, dependent: :destroy
  has_many :mission_notions, dependent: :restrict_with_error
  has_many :missions, -> { order(:position, :id) }, dependent: :destroy

  validates :code, presence: true, uniqueness: { scope: :chapter_id }
  validates :name, presence: true

  scope :ordered, -> { order(:position, :id) }

  def self.math_display_text(text)
    text.gsub(/(?<![[:alnum:]_-])N([0-9]{2})(?![[:alnum:]_-])/) { "M#{Regexp.last_match(1)}" }
  end

  def display_code
    subject.code == "maths" ? self.class.math_display_text(code) : code
  end

  def champion_model
    model_versions.find_by(status: "champion")
  end
end
