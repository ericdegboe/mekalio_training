class ImportBatch < ApplicationRecord
  belongs_to :imported_by, class_name: "User", optional: true
  validates :bundle_name, :imported_at, presence: true
  validates :status, inclusion: { in: %w[completed failed rolled_back] }
  validates :tree_sha256, :registry_sha256, format: { with: /\A[a-f0-9]{64}\z/ }
  validates :pedagogy_sha256, :autonomy_sha256, :v2_batch_sha256, :template_batch_sha256,
    :variable_bank_sha256, :manifest_sha256, format: { with: /\A[a-f0-9]{64}\z/ }, allow_nil: true
end
