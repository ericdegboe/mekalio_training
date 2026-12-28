module Konibench
  class RunBank < ApplicationRecord
    belongs_to :run
    belongs_to :bank
  end
end
