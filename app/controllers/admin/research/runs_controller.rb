class Admin::Research::RunsController < Admin::Research::BaseController
  def index
    @filters = {}
    @runs = paginate(ResearchRun.order(id: :desc).preload(:hypothesis))
  end

  def show
    @run = ResearchRun.find(params[:id])
    @counts = @run.conversations.group(:status).count
  end
end
