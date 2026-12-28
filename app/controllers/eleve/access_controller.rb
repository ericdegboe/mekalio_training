module Eleve
  class AccessController < BaseController
    skip_before_action :require_family
    rate_limit to: 12, within: 5.minutes, only: %i[create signup],
      with: -> { redirect_to eleve_login_path, alert: "Attends quelques minutes avant de réessayer." }

    def new
      redirect_to eleve_root_path if family
    end

    def create
      email = params[:email].to_s.strip.downcase
      account = Pupil::Family.authenticate_by(email: email, password: params[:password].to_s)
      return enter(account) if account

      flash.now[:alert] = "Adresse ou mot de passe incorrect."
      render :new, status: :unprocessable_entity
    end

    def register
      @account = Pupil::Family.new
    end

    def signup
      @account = Pupil::Family.new(params.require(:account).permit(:email, :password, :password_confirmation))
      @account.consented_at = Time.current if params[:consent] == "1"
      return enter(@account) if @account.save

      flash.now[:alert] = "Vérifie l’adresse, le mot de passe et l’accord du parent."
      render :register, status: :unprocessable_entity
    rescue ActiveRecord::RecordNotUnique
      redirect_to eleve_login_path, alert: "Cette adresse est déjà utilisée."
    end

    def destroy
      session.delete(:pupil_family_id)
      session.delete(:pupil_profile_id)
      session.delete(:pupil_active_grade)
      session.delete(:pupil_parent_at)
      redirect_to eleve_login_path, status: :see_other
    end

    private

    def enter(account)
      theme = pupil_theme
      reset_session
      session[:pupil_theme] = theme
      session[:pupil_family_id] = account.id
      session[:pupil_parent_at] = Time.current.to_i
      redirect_to(account.profiles.exists? ? eleve_root_path : eleve_parent_path, status: :see_other)
    end
  end
end
