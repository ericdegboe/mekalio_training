class CurriculumUnit < ApplicationRecord
  belongs_to :curriculum_tree
  belongs_to :grade_level
  has_many :lessons
  has_many :error_families
  # Replay the published order on an existing collection whose original
  # primary keys must survive a resequencing. Aggregate queries, explicit
  # administrative sorts and other units keep their original SQL.
  module PublishedOrder
    def self.columns
      [Arel.sql("(exercises.provenance ->> 'catalogue_position')::integer").asc, :id]
    end

    def order(*columns)
      return super unless columns == [:id] && respond_to?(:proxy_association)
      unit = proxy_association.owner
      return super unless MekaV2::CatalogueEditions.for_unit(unit.code).any? { |e| e.sequence.any? }

      super(*PublishedOrder.columns)
    end
  end
  has_many :exercises, -> { extending(PublishedOrder) }, inverse_of: :curriculum_unit
  has_many :unit_relations, foreign_key: :source_unit_id
  validates :code, uniqueness: { scope: :curriculum_tree_id }
  validate do
    prefix = { "MATH" => "M", "READ" => "R", "CT" => "CT" }[subject]
    errors.add(:code, :invalid) unless subject == curriculum_tree&.subject && code.to_s.start_with?("#{prefix}-#{grade_level&.code}-")
  end

  def strict_hold?
    observation = channel_policy["human_observation"]
    observation.is_a?(Hash) && observation["if_unchecked"] == "hold"
  end
end
