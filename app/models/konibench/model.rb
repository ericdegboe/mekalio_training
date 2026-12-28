module Konibench
  class Model < ApplicationRecord
    has_many :executions, foreign_key: :tutor_model_id, inverse_of: :tutor_model
    has_many :judgments, foreign_key: :judge_model_id, inverse_of: :judge_model
  end
end
