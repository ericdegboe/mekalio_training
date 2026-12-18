class Ci::BaseController < ApplicationController
  layout "ci"
  before_action :private_page
  helper_method :parent_unlocked?

  private

  def private_page
    response.headers["Cache-Control"] = "private, no-store"
    response.headers["Referrer-Policy"] = "same-origin"
    response.headers["X-Robots-Tag"] = "noindex"
  end

  def require_family!
    @family = Ci::Family.find_by(id: session[:ci_family_id])
    return if @family
    request.format.json? ? head(:unauthorized) : redirect_to(ci_root_path)
  end

  def parent_unlocked?
    session[:ci_unlocked_until].to_i > Time.current.to_i
  end

  def require_parent!
    redirect_to ci_parent_path unless parent_unlocked?
  end
end
