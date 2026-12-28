module Konibench
  class JudgmentCheck < ApplicationRecord
    belongs_to :judgment
    belongs_to :criterion
  end
end
