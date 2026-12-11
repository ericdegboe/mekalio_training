require "digest"

class CurriculumUnitVersion < ApplicationRecord
  belongs_to :notion

  validates :title, :course, :exercises, :assessment, presence: true
  validates :version_number, numericality: { only_integer: true, greater_than: 0 }, uniqueness: { scope: :notion_id }
  validates :status, inclusion: { in: %w[to_review] }

  attr_readonly :notion_id, :version_number, :title, :course, :exercises, :assessment, :source_paths, :content_sha256
  before_validation on: :create do
    self.content_sha256 = self.class.digest(course, exercises, assessment)
  end

  def self.digest(course, exercises, assessment)
    Digest::SHA256.hexdigest(JSON.generate([ course, exercises, assessment ]))
  end
end
