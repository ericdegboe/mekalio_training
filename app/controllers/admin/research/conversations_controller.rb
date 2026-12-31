class Admin::Research::ConversationsController < Admin::Research::BaseController
  def index
    @filters = params.permit(:run_id, :mode, :grade, :subject, :status, :q).to_h.compact_blank
    @runs = ResearchRun.where(kind: "distillation").order(id: :desc).pluck(:title, :id)
    rows = SftConversation.where(@filters.except("q"))
    if @filters["q"]
      text = "%#{SftConversation.sanitize_sql_like(@filters["q"].strip)}%"
      rows = rows.where("code ILIKE ? OR exercise_code ILIKE ?", text, text)
    end
    @conversations = paginate(rows.order(run_id: :desc, code: :asc).preload(:run)
      .select(:id, :run_id, :code, :exercise_code, :grade, :subject, :mode, :status, :turn_count, :score_pct, :rejection_reason))
  end

  def show
    @conversation = SftConversation.find(params[:id])
    @items = @conversation.items.preload(:dataset).order(:id)
  end
end
