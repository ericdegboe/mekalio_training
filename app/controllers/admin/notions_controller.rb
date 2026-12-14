module Admin
  class NotionsController < BaseController
    include UnitEvaluationCases
    include UnitDialogueSituations

    RESOURCE_SECTIONS = {
      "scenes" => "Scènes", "entrainement" => "Situations d’entraînement",
      "evaluation_ia" => "Situations d’évaluation du coach", "data" => "Data synthétique"
    }.freeze
    UNIT_SECTIONS = %w[cours exercices evaluation avis].freeze

    def show
      @notion = Notion.includes(chapter: %i[grade_level subject]).find(params[:id])
      @unit_versions = @notion.curriculum_unit_versions.order(version_number: :desc)
      @version_numbers = @unit_versions.pluck(:version_number)
      @from_catalogue = params[:from] == "catalogue"
      @tab = params[:tab].presence_in(%w[unit invariants exercises ai_tests dialogues datasets runs duels]) || (@version_numbers.any? ? "unit" : "invariants")
      @tab = "unit" if @from_catalogue
      raise ActiveRecord::RecordNotFound if @from_catalogue && @version_numbers.empty?
      if @tab == "unit" && @version_numbers.any?
        @unit = @unit_versions.find_by!(version_number: params[:version].presence || @version_numbers.first)
        sections = @from_catalogue ? UNIT_SECTIONS + RESOURCE_SECTIONS.keys : UNIT_SECTIONS
        @unit_section = params[:section].presence_in(sections) || "cours"
        case @unit_section
        when "scenes"
          unit_exercises = @notion.exercises.active_situations.reorder(:code)
          keys = unit_exercises.map(&:scene_key).compact.uniq
          @scenes = SceneLibrary::TITLES.slice(*keys).sort.to_h
          @parametric_scenes = {}
          unit_exercises.each do |ex|
            next if ex.scene_key.blank? || @scenes.key?(ex.scene_key) || @parametric_scenes.key?(ex.scene_key)
            spec = ex.tool_scene_spec
            next unless spec

            @parametric_scenes[ex.scene_key] = {
              title: ex.scene_display_title || ex.scene_key,
              tool_id: spec.fetch("tool_id"),
              spec: spec,
              source_code: Array(ex.metadata["curriculum_source_codes"]).first,
              split: ex.split
            }
          end
          if params[:scene_key].present?
            @scene_key = params[:scene_key]
            if @scenes.key?(@scene_key)
              @scene_title = @scenes.fetch(@scene_key)
            elsif (param_scene = @parametric_scenes[@scene_key])
              @scene_title = param_scene.fetch(:title)
              @scene_tool_spec = param_scene.fetch(:spec)
              @scene_tool_id = param_scene.fetch(:tool_id)
              @scene_source_code = param_scene[:source_code]
            else
              raise ActiveRecord::RecordNotFound
            end
          end
        when "entrainement"
          @situation_generation = params[:sit_gen].presence_in(%w[active v1]) || "active"
          @has_v1_archive = @notion.exercises.v1_archive.exists? && @notion.exercises.where("exercises.code LIKE ?", "CI-SYN-V2-%").exists?
          @training = @notion.exercises.by_split("train").for_generation(@situation_generation).reorder(:code)
        when "evaluation_ia"
          load_evaluation_cases(@notion, generation: params[:sit_gen].presence || "active")
        when "data"
          load_dialogue_situations(@notion, generation: params[:dlg_gen].presence || "active")
        end
        if @unit_section == "evaluation"
          @bilan_cards = @notion.exercises.by_split("bilan").order(:id).each_with_object({}) do |exercise, cards|
            exercise.bilan_item_codes.each { |code| cards[code] ||= exercise }
          end
        end
        if @unit_section == "avis"
          @unit_reviews = TeacherReview.authentic.submitted.where(review_type: "unit_review", item_key: "unit_version_#{@unit.id}")
            .includes(:user).order(submitted_at: :desc, id: :desc)
        end
      end
      if @unit && turbo_frame_request_id == "curriculum_unit"
        return render partial: "curriculum_unit"
      end
      return render(:catalogue_unit) if @from_catalogue

      @exercises = @notion.exercises.active_situations.includes(:exercise_versions, :teacher_reviews)
      @student_exercises = @exercises.select { |exercise| exercise.split == "train" }
      @ai_exercises = @exercises.select(&:ai_benchmark?)
      @dialogues = @notion.simulated_dialogues.with_situation
      @datasets = @notion.dataset_versions.includes(:model_versions)
      @runs = @notion.training_runs.includes(:dataset_version, :model_versions)
      @models = @notion.model_versions.leaderboard.includes(:training_run, :dataset_version)
      @duels = @notion.blind_duels.includes(:blind_duel_items)
    end
  end
end
