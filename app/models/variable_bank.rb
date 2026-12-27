class VariableBank < ApplicationRecord
  belongs_to :grade_level, optional: true
  validates :code, presence: true, uniqueness: true
  validates :entries, :schema_version, presence: true
  before_validation do
    self.content_sha256 = Meka::Exercise.digest([entries, defaults, constraints])
  end
end
