module Admin
  class ScenesController < BaseController
    def index
      @scenes = SceneLibrary::TITLES
    end

    def show
      @scene_key = params[:key]
      if SceneLibrary::TITLES.key?(@scene_key)
        @scene_title = SceneLibrary::TITLES.fetch(@scene_key)
      elsif (exercise = Exercise.find_by(scene_key: @scene_key)) && (spec = exercise.tool_scene_spec)
        @scene_title = exercise.scene_display_title || @scene_key
        @scene_tool_spec = spec
        @scene_tool_id = spec.fetch("tool_id")
        @scene_source_code = Array(exercise.metadata["curriculum_source_codes"]).first
      else
        raise ActiveRecord::RecordNotFound
      end
    end
  end
end
