class Admin::Research::HypothesesController < Admin::Research::BaseController
  before_action :load_editable, only: %i[edit update]

  def index
    @hypotheses = ResearchHypothesis.order(id: :desc).preload(:runs)
  end

  def show
    @hypothesis = ResearchHypothesis.find(params[:id])
    @runs = @hypothesis.runs.order(:id)
    @plan = ::Research::Registry.plan_for(@hypothesis)
  end

  def new
    @hypothesis = ResearchHypothesis.new
    render :form
  end

  def create
    @hypothesis = ResearchHypothesis.new(created_by_id: current_user.id)
    @hypothesis.code = params.require(:research_hypothesis).permit(:code)[:code].to_s.strip.upcase
    save_hypothesis
  end

  def edit
    render :form
  end

  def update
    save_hypothesis
  end

  private

  def load_editable
    @hypothesis = ResearchHypothesis.find(params[:id])
    head :forbidden if @hypothesis.status == "completed"
  end

  def save_hypothesis
    input = params.require(:research_hypothesis)
    @hypothesis.assign_attributes(input.permit(:lock_version)) if @hypothesis.persisted?
    if @hypothesis.protocol_locked?
      @hypothesis.assign_attributes(input.permit(:verdict, :findings, :limitations, :decision, :next_question))
      @hypothesis.status = "completed"
    else
      @hypothesis.assign_attributes(input.permit(:title, :hypothesis, :rationale, :baseline, :success_criteria))
      usd = input[:budget_usd].to_s.strip.tr(",", ".").presence
      units = input[:colab_budget].to_s.strip.tr(",", ".").presence
      if (usd && !usd.match?(/\A\d{1,8}(\.\d{1,6})?\z/)) || (units && !units.match?(/\A\d{1,6}(\.\d{1,4})?\z/))
        @hypothesis.errors.add(:base, "Vérifiez les plafonds de dépenses.")
        return render :form, status: :unprocessable_entity
      end
      @hypothesis.budget_micro_usd = usd && (BigDecimal(usd) * 1_000_000).to_i if input.key?(:budget_usd)
      @hypothesis.colab_budget = units if input.key?(:colab_budget)
    end
    ::Research::Registry.save!(@hypothesis)
    redirect_to admin_research_hypothesis_path(@hypothesis), notice: "Hypothèse enregistrée.", status: :see_other
  rescue ActiveRecord::StaleObjectError
    redirect_to admin_research_hypothesis_path(@hypothesis), alert: "La fiche a changé. Relisez-la avant de poursuivre.", status: :see_other
  rescue ActiveRecord::RecordInvalid
    render :form, status: :unprocessable_entity
  rescue ::Research::Registry::Error => e
    @hypothesis.errors.add(:base, e.message)
    render :form, status: :unprocessable_entity
  end
end
