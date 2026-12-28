module Konibench
  class LeaderboardEntry < ApplicationRecord
    belongs_to :run
    belongs_to :tutor_model, class_name: "Konibench::Model"
  end
end
