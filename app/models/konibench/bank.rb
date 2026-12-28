module Konibench
  class Bank < ApplicationRecord
    has_many :scenarios
    has_many :run_banks
    has_many :runs, through: :run_banks
  end
end
