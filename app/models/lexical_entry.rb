class LexicalEntry < ApplicationRecord
  validates :category, :singular, :subject_scopes, presence: true
  validates :singular, uniqueness: { case_sensitive: false, scope: %i[category language] }
  validates :singular, :plural, format: { with: /\A[[:alpha:]’'-]+\z/ }, allow_nil: true
  validates :gender, inclusion: { in: %w[f m n] }
  validates :onset, inclusion: { in: %w[c v] }
end
