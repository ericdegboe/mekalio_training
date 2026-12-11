module Admin
  class MissionsController < BaseController
    before_action :require_admin_write!, only: %i[new create assign]

    def index
      @missions = Mission.includes(:notion, :additional_notions, :blind_duel, mission_assignments: :user).order(:position, id: :desc)
      @recent_reviews = TeacherReview.authentic.submitted.includes(:user, :mission, :exercise, :training_example, :blind_duel_item).order(submitted_at: :desc).limit(15)
      version_ids = @recent_reviews.filter_map { |review| review.reviewed_content&.dig("unit", "id") }
      @unit_versions_by_id = CurriculumUnitVersion.where(id: version_ids).select(:id, :notion_id, :version_number).index_by(&:id)
    end

    def show
      @mission = Mission.includes(:notion, :additional_notions, mission_assignments: :user).find(params[:id])
      @items = @mission.ordered_target_items(include_documents: false)
      @teachers = User.available_for_login.teachers.where.not(id: @mission.mission_assignments.select(:user_id)).order(:name) if current_user.admin?
    end

    def new
      @mission = Mission.new(mission_type: params[:mission_type].presence_in(Mission::TYPES) || "review_unit")
      load_form
    end

    def create
      @mission = Mission.new(mission_type: params[:mission_type], title: params[:title].to_s.strip, description: params[:description],
        status: "active", created_by: current_user, guidelines: params[:guidelines],
        due_at: params[:due_days].present? ? params[:due_days].to_i.days.from_now : 3.days.from_now,
        estimated_minutes: params[:estimated_minutes].presence || 20)
      MissionSelection.new(@mission, params).save!
      redirect_to admin_mission_path(@mission), notice: "Mission créée. Tu peux maintenant l’attribuer aux enseignants."
    rescue MissionSelection::Invalid, ActiveRecord::RecordNotFound, ActiveRecord::RecordInvalid => e
      message = e.is_a?(ActiveRecord::RecordNotFound) ? "Le contenu sélectionné est introuvable." : e.message
      @mission.errors.add(:base, message) if @mission.errors.empty?
      load_form
      render :new, status: :unprocessable_entity
    end

    def assign
      @mission = Mission.find(params[:id])
      ids = Array(params[:user_ids].presence || params[:user_id]).reject(&:blank?).uniq
      @mission.with_lock do
        raise MissionSelection::Invalid, "Choisis au moins un enseignant." if ids.empty?
        raise MissionSelection::Invalid, "Cette mission est fermée." unless @mission.status == "active"
        @mission.blind_duel&.lock!
        raise MissionSelection::Invalid, "La comparaison est fermée ou incomplète." unless @mission.supports_teacher_review?
        teachers = User.available_for_login.teachers.find(ids)
        teachers.each do |teacher|
          @mission.mission_assignments.find_or_create_by!(user: teacher) do |assignment|
            assignment.assigned_by = current_user
          end
        end
      end
      redirect_to admin_mission_path(@mission), notice: "Attribution enregistrée."
    rescue MissionSelection::Invalid, ActiveRecord::RecordInvalid => e
      redirect_to admin_mission_path(@mission), alert: e.message
    rescue ActiveRecord::RecordNotFound
      raise if @mission.nil?
      redirect_to admin_mission_path(@mission), alert: "Un des enseignants sélectionnés est indisponible."
    end

    def export_reviews
      return head :forbidden unless current_user.admin?

      data = TeacherReviewExport.new.as_json(exported_by: current_user, mapping_key: :sealed_mapping_admin_only)
      send_data JSON.pretty_generate(data),
                filename: "mekalio_teacher_reviews_#{Time.current.strftime('%Y%m%d_%H%M')}.json",
                type: "application/json"
    end

    private

    def load_form
      @notions = Notion.includes(chapter: %i[grade_level subject]).ordered
      @unit_versions = CurriculumUnitVersion.select(:id, :notion_id, :title, :version_number)
        .includes(notion: { chapter: %i[grade_level subject] }).order(:notion_id, version_number: :desc)
      @duels = BlindDuel.where(status: "open").includes(:notion, :blind_duel_items).order(created_at: :desc).select do |duel|
        duel.blind_duel_items.any? && duel.blind_duel_items.all?(&:teacher_pair?)
      end
      @exercise_notion_ids = Exercise.student_program.distinct.pluck(:notion_id)
      datasets = DatasetVersion.from(MissionSelection.help_datasets, :dataset_versions).select(:id)
      @help_notion_ids = TrainingExample.train_split.joins(:dataset_version).where(dataset_version_id: datasets)
        .distinct.pluck("dataset_versions.notion_id")
      @selected_unit_ids = Array(params[:unit_version_ids].presence || params[:unit_version_id]).map(&:to_i)
      @selected_notion_ids = Array(params[:notion_ids].presence || params[:notion_id]).map(&:to_i)
      @selected_duel_id = params[:blind_duel_id].to_i
    end
  end
end
