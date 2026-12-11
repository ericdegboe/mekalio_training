module Admin
  class DatasetsController < BaseController
    def index
      @datasets = DatasetVersion.includes(:notion, :training_runs, :model_versions).order(frozen_at: :desc, id: :desc)
    end

    def show
      @dataset = DatasetVersion.includes(:notion, :training_runs, :model_versions).find(params[:id])
      @split = params[:split].presence
      examples = @dataset.examples_for_display
      @counts = examples.group(:split).count
      scope = examples.includes(:simulated_dialogue, :exercise, :parent_example, :teacher_reviews).order(:split, :code)
      scope = scope.where(split: @split) if @split.in?(%w[train val])
      @examples = scope
    end
  end
end
