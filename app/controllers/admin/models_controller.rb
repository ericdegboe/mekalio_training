module Admin
  class ModelsController < BaseController
    before_action :require_admin_write!, only: %i[decide]

    def index
      @models = ModelVersion.leaderboard.includes(:notion, :training_run, :dataset_version, :decision_by)
      @champion = @models.find { |m| m.status == "champion" }
    end

    def show
      @model = ModelVersion.includes(:notion, :training_run, :dataset_version, :decision_by).find(params[:id])
      @score_duel = BlindDuel.find_by(code: @model.metrics_summary["score_duel_code"]) if @model.metrics_summary["score_duel_code"].present?
      @benchmark = params[:benchmark].presence
      scope = @model.model_predictions.includes(:exercise).order(:benchmark_name, :case_code)
      scope = scope.for_benchmark(@benchmark) if @benchmark
      @predictions = scope
      @benchmark_counts = @model.model_predictions.group(:benchmark_name).count
    end

    def prediction
      @model = ModelVersion.find(params[:id])
      @prediction = @model.model_predictions.find(params[:prediction_id])
      @checks = @prediction.auto_checks
    end

    def decide
      @model = ModelVersion.find(params[:id])
      decision = params[:status].to_s
      rationale = params[:decision_rationale].to_s.strip

      unless ModelVersion::STATUSES.include?(decision)
        return redirect_to admin_model_path(@model), alert: "Statut de décision invalide."
      end

      if decision == "champion"
        @model.promote_to_champion!(by_user: current_user, rationale: rationale)
      else
        @model.update!(
          status: decision,
          decision_rationale: rationale.presence || @model.decision_rationale,
          decision_by: current_user,
          decision_made_at: Time.current
        )
      end

      redirect_to admin_model_path(@model), notice: "Décision enregistrée : #{@model.name} → #{@model.status_label}."
    end
  end
end
