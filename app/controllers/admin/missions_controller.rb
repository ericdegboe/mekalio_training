module Admin
  class MissionsController < BaseController
    before_action :require_admin_write!, only: %i[create assign]

    def index
      @missions = Mission.includes(:notion, :blind_duel, mission_assignments: :user).order(:position, id: :desc)
      @teachers = User.available_for_login.teachers.order(:name)
      @notions = Notion.includes(chapter: :subject).ordered
      @duels = BlindDuel.where(status: "open").includes(:blind_duel_items).order(created_at: :desc).select do |duel|
        duel.blind_duel_items.any? && duel.blind_duel_items.all?(&:teacher_pair?)
      end
      @recent_reviews = TeacherReview.authentic.submitted.includes(:user, :mission, :exercise, :training_example, :blind_duel_item).order(submitted_at: :desc).limit(15)
    end

    def create
      notion = Notion.find(params[:notion_id])
      mtype = params[:mission_type].to_s
      target_ids = case mtype
                   when "review_exercises"
                     notion.exercises.where(split: %w[train bilan]).order(:code).limit(12).pluck(:id)
                   when "spontaneous_help"
                     ds = notion.dataset_versions.find_by(status: "frozen") || notion.dataset_versions.first
                     ds ? ds.training_examples.train_split.limit(8).pluck(:id) : []
                   when "blind_duel"
                     duel = notion.blind_duels.find_by(id: params[:blind_duel_id])
                     duel ? duel.blind_duel_items.limit(10).pluck(:id) : []
                   else
                     []
                   end

      return redirect_to admin_missions_path, alert: "Aucune situation disponible pour cette notion et ce type de mission." if target_ids.empty?

      mission = Mission.new(
        notion: notion,
        blind_duel_id: duel&.id,
        created_by: current_user,
        code: "MIS-#{notion.code}-#{SecureRandom.hex(2).upcase}",
        title: params[:title].presence || "Mission #{mtype.humanize} (#{notion.code})",
        description: params[:description],
        mission_type: mtype,
        status: "active",
        due_at: params[:due_days].present? ? params[:due_days].to_i.days.from_now : 3.days.from_now,
        estimated_minutes: (params[:estimated_minutes].presence || 20).to_i,
        target_item_ids: target_ids,
        guidelines: params[:guidelines]
      )

      Mission.transaction do
        duel&.lock!
        check_format!(mission)
        teacher_ids = Array(params[:teacher_ids]).reject(&:blank?).uniq
        teachers = User.available_for_login.teachers.find(teacher_ids)
        mission.save!
        teachers.each { |teacher| assign_teacher(mission, teacher) }
      end

      redirect_to admin_missions_path, notice: "Mission « #{mission.title} » créée (#{mission.item_count} items)."
    rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotFound => e
      redirect_to admin_missions_path, alert: "Impossible de créer la mission : #{e.message}"
    end

    def assign
      mission = Mission.find(params[:id])
      user = User.available_for_login.teachers.find(params[:user_id])
      Mission.transaction do
        mission.blind_duel&.lock!
        check_format!(mission)
        assign_teacher(mission, user)
      end
      redirect_to admin_missions_path, notice: "#{user.name} assigné(e) à « #{mission.title} »."
    rescue ActiveRecord::RecordInvalid => e
      redirect_to admin_missions_path, alert: e.message
    end

    def export_reviews
      return head :forbidden unless current_user.admin?

      data = TeacherReviewExport.new.as_json(exported_by: current_user, mapping_key: :sealed_mapping_admin_only)
      send_data JSON.pretty_generate(data),
                filename: "mekalio_teacher_reviews_#{Time.current.strftime('%Y%m%d_%H%M')}.json",
                type: "application/json"
    end

    private

    def check_format!(mission)
      return if mission.supports_teacher_review?
      mission.errors.add(:base, "Sélectionne un duel ouvert avec une paire A/B pour chaque situation.")
      raise ActiveRecord::RecordInvalid, mission
    end

    def assign_teacher(mission, teacher)
      MissionAssignment.find_or_create_by!(mission: mission, user: teacher) do |assignment|
        assignment.assigned_by = current_user
        assignment.total_items_count = mission.item_count
      end
    end
  end
end
