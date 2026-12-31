class Admin::Research::ItemsController < Admin::Research::BaseController
  def show
    @dataset = SftDataset.find(params[:dataset_id])
    @item = @dataset.items.with_history_format.find(params[:id])
  end
end
