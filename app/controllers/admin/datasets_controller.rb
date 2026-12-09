module Admin
  class DatasetsController < BaseController
    def index
      @datasets = DatasetVersion.includes(:notion, :training_runs, :model_versions).order(frozen_at: :desc, id: :desc)
    end

    def show
      @dataset = DatasetVersion.includes(:notion, :training_runs, :model_versions).find(params[:id])
      @split = params[:split].presence
      scope = @dataset.training_examples.includes(:simulated_dialogue, :exercise, :parent_example, :teacher_reviews).order(:split, :code)
      scope = scope.where(split: @split) if @split.in?(%w[train val])
      @examples = scope
    end
  end
end
