class Admin::Research::BaseController < Admin::BaseController
  prepend_before_action :no_store
  before_action do
    if !current_user.admin?
      head :forbidden
    elsif !request.format.html?
      head :not_acceptable
    end
  end

  private

  def paginate(rows)
    @count = rows.count(:all)
    @pages = [(@count / 25.0).ceil, 1].max
    @page = params[:page].to_s.to_i.clamp(1, @pages)
    rows.offset((@page - 1) * 25).limit(25)
  end
end
