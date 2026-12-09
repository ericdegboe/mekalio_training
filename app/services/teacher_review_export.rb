class TeacherReviewExport
  def initialize(review_type: nil, only_unexported: false)
    @reviews = TeacherReview.authentic.submitted.includes(
      :user, :mission, :exercise, :training_example, blind_duel_item: :blind_duel
    ).order(:submitted_at, :id)
    @reviews = @reviews.where(review_type: review_type) if review_type.present?
    @reviews = @reviews.where(exported_to_dataset_id: nil) if only_unexported
  end

  def as_json(exported_by:, mapping_key:)
    rows = @reviews.map do |review|
      snapshot = review.reviewed_content
      item = review.blind_duel_item
      row = {
        id: review.id,
        mission_code: review.mission.code,
        review_type: review.review_type,
        origin: review.origin,
        reviewer_code: review.user.code,
        item_key: review.item_key,
        exercise_code: review.exercise&.code,
        training_example_code: review.training_example&.code,
        blind_duel_case: item&.case_code,
        exported_to_dataset_id: review.exported_to_dataset_id,
        duration_seconds: review.duration_seconds,
        submitted_at: review.submitted_at&.iso8601,
        reviewed_content: snapshot&.except("sealed_mapping", "sealed_model_codes"),
        payload: review.payload
      }
      if item&.blind_duel&.results_releasable? && snapshot&.key?("sealed_mapping")
        row[mapping_key] = snapshot.fetch("sealed_mapping")
        row[:sealed_model_codes] = snapshot.fetch("sealed_model_codes") if snapshot.key?("sealed_model_codes")
      end
      row
    end
    { exported_at: Time.current.iso8601, exported_by: exported_by.code, count: rows.size, reviews: rows }
  end
end
