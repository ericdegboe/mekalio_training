module Eleve
  class ParentsController < BaseController
    before_action :require_parent, only: %i[create update]
    rate_limit to: 8, within: 5.minutes, only: :unlock,
      with: -> { redirect_to eleve_parent_path, alert: "Attends quelques minutes avant de réessayer." }

    def show
      @unlocked = parent_unlocked?
      return unless @unlocked

      @profiles = family.profiles.includes(studies: :curriculum_unit)
        .in_order_of(:grade, MekaV2::Pupil::Navigation::GRADES.keys).order(:nickname, :id)
      @new_profile ||= family.profiles.build
    end

    def unlock
      if family.authenticate(params[:password].to_s)
        session[:pupil_parent_at] = Time.current.to_i
        redirect_to eleve_parent_path, status: :see_other
      else
        flash.now[:alert] = "Mot de passe incorrect."
        render :show, status: :unprocessable_entity
      end
    end

    def create
      @new_profile = family.profiles.build(profile_params)
      return redirect_to(eleve_parent_path, status: :see_other) if @new_profile.save

      flash.now[:alert] = "Vérifie le surnom et la classe."
      show
      render :show, status: :unprocessable_entity
    end

    def update
      child = family.profiles.find(params[:id])
      if child.update(profile_params)
        session.delete(:pupil_active_grade) if child.saved_change_to_grade? && child.id == session[:pupil_profile_id]
        redirect_to eleve_parent_path, status: :see_other
      else
        @editing_profile = child
        flash.now[:alert] = "Vérifie le surnom et la classe."
        show
        render :show, status: :unprocessable_entity
      end
    end

    private

    def profile_params = params.require(:profile).permit(:nickname, :grade, :auto_read)

    def require_parent
      redirect_to eleve_parent_path unless parent_unlocked?
    end

    def parent_unlocked?
      timestamp = session[:pupil_parent_at]
      timestamp.is_a?(Integer) && timestamp >= 15.minutes.ago.to_i
    end
  end
end
