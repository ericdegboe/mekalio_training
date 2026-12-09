module Admin
  class TrainingRunsController < BaseController
    def index
      @runs = TrainingRun.includes(:notion, :dataset_version, :model_versions).chronological
    end

    def show
      @run = TrainingRun.includes(:notion, :dataset_version, :model_versions).find(params[:id])
    end
  end
end
