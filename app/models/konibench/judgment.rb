module Konibench
  class Judgment < ApplicationRecord
    belongs_to :execution
    belongs_to :judge_model, class_name: "Konibench::Model", optional: true
    belongs_to :reviewer_user, -> { readonly }, class_name: "::User", optional: true, autosave: false
    has_many :judgment_checks
  end
end
