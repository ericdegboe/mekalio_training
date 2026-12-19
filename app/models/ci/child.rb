class Ci::Child < ApplicationRecord
  belongs_to :family, class_name: "Ci::Family", inverse_of: :children
  has_many :attempts, class_name: "Ci::Attempt", inverse_of: :child, dependent: :destroy
  normalizes :nickname, with: ->(s) { s.strip.squish }
  validates :nickname, presence: true, length: { maximum: 24 }, uniqueness: { scope: :family_id, case_sensitive: false }
  validates :avatar, inclusion: { in: 0..5 }

  before_update :remember_primary_promotion, if: :will_save_change_to_progress?

  private

  # Grade access is independent of the CI evaluator and its replay campaigns.
  # A missed recall after completion must not lock CP again.
  def remember_primary_promotion
    return unless [nil, "CI"].include?(progress.dig("primary", "unlocked"))
    previous = progress_in_database
    return unless Ci::Catalog::SUBJECTS.keys.any? { |subject| progress[subject] != previous[subject] }
    return unless Ci::PrimaryProgramme.ci_passed?(progress) || Ci::PrimaryProgramme.ci_passed?(previous)

    progress["primary"] = progress.fetch("primary", {}).merge("unlocked" => "CP2")
  end
end
