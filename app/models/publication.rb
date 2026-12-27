class Publication < ApplicationRecord
  KONIBENCH_SLUG = "konibench".freeze
  MEKA_PRIMARY_1_SLUG = "meka-primary-1".freeze

  GALLERY = {
    "eleve-tablette" => "Élève et tablette", "enseignant-tablette" => "Enseignant et tablette",
    "konibench-evaluation" => "KoniBench", "beta-famille" => "Famille",
    "meka-primary-one" => "MEKA Primary One · Mathématiques et logique",
    "meka-primary-one-graphes" => "MEKA Primary One · Graphiques en noir et blanc",
    "lecture" => "Lecture", "mathematiques" => "Mathématiques", "pensee-critique" => "Pensée critique",
    "relecture" => "Relecture", "tablette" => "Tablette", "enseignant" => "Enseignant", "eleve" => "Élève"
  }.freeze

  belongs_to :category, class_name: "PublicationCategory", optional: true
  has_and_belongs_to_many :authors, class_name: "PublicationAuthor"
  scope :published, -> { where(published_at: ..Time.current).order(published_at: :desc, id: :desc) }
  scope :with_credits, -> { includes(:authors, :category) }

  normalizes :title, with: ->(value) { value.squish }
  before_validation :generate_slug, if: -> { slug.blank? && title.present? }
  validates :title, presence: true, length: { maximum: 180 }
  validates :slug, uniqueness: true
  validates :summary, :body, :category, :authors, presence: true, if: :published_at?
  validates :cover, inclusion: { in: GALLERY.keys }, allow_blank: true

  def self.headline
    where.not(featured_at: nil).reorder(Arel.sql("GREATEST(featured_at, published_at) DESC"), id: :desc).first || first
  end

  def status
    return "Brouillon" unless published_at
    published_at.future? ? "Programmé" : "Publié"
  end

  def featured=(value)
    self.featured_at = ActiveModel::Type::Boolean.new.cast(value) ? (featured_at || Time.current) : nil
  end

  def featured
    featured_at.present?
  end

  private

  def generate_slug
    base = title.parameterize.presence || "article"
    self.slug = base
    suffix = 1
    while self.class.exists?(slug: slug)
      suffix += 1
      self.slug = "#{base}-#{suffix}"
    end
  end
end
