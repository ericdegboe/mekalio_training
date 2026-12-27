class ApplicationController < ActionController::Base
  allow_browser versions: :modern

  helper_method :current_user, :logged_in?

  private

  def current_user
    return @current_user if defined?(@current_user)
    @current_user = session[:v2_user_id] ? User.available_for_login.find_by(id: session[:v2_user_id]) : nil
  end

  def logged_in?
    current_user.present?
  end

  def require_login!
    return if logged_in?
    redirect_to login_path, alert: "Connecte-toi pour accéder à MeKalio."
  end

  def require_admin_space!
    require_login!
    return if performed?
    unless current_user.can_access_admin_space?
      redirect_to login_path, alert: "Accès réservé à l’espace Admin / Relecteur."
    end
  end

  def require_admin_write!
    require_admin_space!
    return if performed?
    unless current_user.can_write_admin?
      respond_to do |format|
        format.html { redirect_back fallback_location: admin_root_path, alert: "Compte Relecteur en lecture seule : modification interdite." }
        format.json { render json: { error: "Forbidden: read-only viewer" }, status: :forbidden }
      end
    end
  end

end
