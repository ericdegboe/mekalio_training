class Admin::Research::DatasetsController < Admin::Research::BaseController
  def index
    @datasets = SftDataset.order(id: :desc)
  end

  def show
    @dataset = SftDataset.find(params[:id])
    @coverage = @dataset.coverage_summary
    @filters = params.permit(:split, :item_kind, :q, :history_format).to_h.compact_blank
    rows = @dataset.items.with_history_format.where(@filters.slice("split", "item_kind"))
    if @filters["history_format"]
      rows = rows.where("#{SftDatasetItem::HISTORY_FORMAT} = ?", @filters["history_format"])
    end
    if @filters["q"]
      text = "%#{SftDatasetItem.sanitize_sql_like(@filters["q"].strip)}%"
      rows = rows.where("sft_dataset_items.code ILIKE ? OR sft_conversations.exercise_code ILIKE ?", text, text)
    end
    @items = paginate(rows.order(:id))
  end
end
