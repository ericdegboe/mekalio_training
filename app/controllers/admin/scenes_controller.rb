module Admin
  class ScenesController < BaseController
    def index
      @scenes = SceneLibrary::TITLES
    end

    def show
      @scene_key = params[:key]
      @scene_title = SceneLibrary::TITLES.fetch(@scene_key) { raise ActiveRecord::RecordNotFound }
    end
  end
end
