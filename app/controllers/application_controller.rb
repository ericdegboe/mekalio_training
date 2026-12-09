class ApplicationController < ActionController::Base
  allow_browser versions: :modern

  helper_method :current_user, :logged_in?

  private

  def current_user
    return @current_user if defined?(@current_user)
    @current_user = session[:user_id] ? User.available_for_login.find_by(id: session[:user_id]) : nil
  end

  def logged_in?
    current_user.present?
  end

  def require_login!
    return if logged_in?
    redirect_to login_path, alert: "Connecte-toi pour accéder à Meka Lab."
  end

  def require_admin_space!
    require_login!
    return if performed?
    unless current_user.can_access_admin_space?
      redirect_to expert_root_path, alert: "Accès réservé à l’espace Admin / Observateur."
    end
  end

  def require_admin_write!
    require_admin_space!
    return if performed?
    unless current_user.can_write_admin?
      respond_to do |format|
        format.html { redirect_back fallback_location: admin_root_path, alert: "Compte Observateur en lecture seule : modification interdite." }
        format.json { render json: { error: "Forbidden: read-only viewer" }, status: :forbidden }
      end
    end
  end

  def require_expert_space!
    require_login!
    return if performed?
    unless current_user.can_access_expert_space?
      redirect_to admin_root_path, alert: "L’espace Enseignant n’est pas actif pour un compte Observateur."
    end
  end
end
