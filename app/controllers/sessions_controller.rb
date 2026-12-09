class SessionsController < ApplicationController
  layout "auth", only: %i[new create]

  def home
    if logged_in?
      redirect_to(current_user.can_access_admin_space? ? admin_root_path : expert_root_path)
    else
      redirect_to login_path
    end
  end

  def new
    redirect_to(current_user.can_access_admin_space? ? admin_root_path : expert_root_path) if logged_in?
  end

  def create
    email = params[:email].to_s.strip.downcase
    user = User.available_for_login.find_by(email: email)
    if user&.authenticate(params[:password].to_s)
      reset_session
      session[:user_id] = user.id
      user.update_column(:last_sign_in_at, Time.current)
      dest = user.can_access_admin_space? ? admin_root_path : expert_root_path
      redirect_to dest, notice: "Bienvenue, #{user.name}."
    else
      flash.now[:alert] = "Email ou mot de passe incorrect."
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    reset_session
    redirect_to login_path, notice: "Déconnecté avec succès."
  end
end
