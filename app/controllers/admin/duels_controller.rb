module Admin
  class DuelsController < BaseController
    before_action :require_admin_write!, only: :complete

    def index
      @duels = BlindDuel.includes(:notion, :blind_duel_items).order(conducted_at: :desc, id: :desc)
    end

    def complete
      duel = BlindDuel.find(params[:id])
      duel.with_lock do
        if duel.ready_to_close?
          duel.update!(status: "completed")
          duel.missions.where(mission_type: "blind_duel", status: "active").update_all(status: "completed", updated_at: Time.current)
        end
      end
      redirect_to admin_duel_path(duel)
    end

    def show
      @duel = BlindDuel.includes(:notion, blind_duel_items: [ :exercise, { teacher_reviews: :user } ]).find(params[:id])
      @can_reveal = @duel.results_releasable? && (current_user.admin? || @duel.evaluator_type != "teacher_blind")
      @revealed = @can_reveal && params[:reveal] == "1"
      @models_by_id = ModelVersion.where(id: Array(@duel.model_version_ids)).index_by(&:id)
    end
  end
end
