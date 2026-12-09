class ModelPrediction < ApplicationRecord
  belongs_to :model_version
  belongs_to :exercise, optional: true

  validates :benchmark_name, presence: true
  validates :case_code, presence: true, uniqueness: { scope: %i[model_version_id benchmark_name] }

  scope :for_benchmark, ->(name) { name.present? ? where(benchmark_name: name) : all }
end
