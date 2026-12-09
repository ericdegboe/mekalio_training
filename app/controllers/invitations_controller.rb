class InvitationsController < ApplicationController
  layout "auth"

  before_action :load_invited_user

  def show
  end

  def update
    password = params[:password].to_s
    confirmation = params[:password_confirmation].to_s
    if password.length < 8
      flash.now[:alert] = "Le mot de passe doit contenir au moins 8 caractères."
      return render :show, status: :unprocessable_entity
    end
    if password != confirmation
      flash.now[:alert] = "Les deux mots de passe ne correspondent pas."
      return render :show, status: :unprocessable_entity
    end

    @invited_user.update!(
      password: password,
      invitation_accepted_at: Time.current,
      invitation_token: nil,
      active: true
    )
    reset_session
    session[:user_id] = @invited_user.id
    dest = @invited_user.can_access_admin_space? ? admin_root_path : expert_root_path
    redirect_to dest, notice: "Invitation acceptée ! Bienvenue dans Meka Lab, #{@invited_user.name}."
  end

  private

  def load_invited_user
    @invited_user = User.available_for_login.find_by(invitation_token: params[:token])
    unless @invited_user
      redirect_to login_path, alert: "Ce lien d’invitation est invalide ou a déjà été utilisé."
    end
  end
end
