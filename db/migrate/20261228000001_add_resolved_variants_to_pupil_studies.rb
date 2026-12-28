class AddResolvedVariantsToPupilStudies < ActiveRecord::Migration[8.0]
  def change
    add_column :pupil_studies, :resolved_variant, :jsonb
  end
end
