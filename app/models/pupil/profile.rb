module Pupil
  class Profile < ApplicationRecord
    belongs_to :family, inverse_of: :profiles
    has_many :studies, inverse_of: :profile, dependent: :destroy

    normalizes :nickname, with: ->(name) { name.squish }
    validates :nickname, presence: true, length: { maximum: 24 }
    validates :grade, inclusion: { in: MekaV2::Sources::GRADES }
    validates :auto_read, inclusion: { in: [true, false] }
    before_validation :default_auto_read, on: :create

    private

    def default_auto_read
      self.auto_read = %w[CI CP2].include?(grade) if auto_read.nil?
    end
  end
end
