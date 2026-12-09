module Admin
  class ExpertsController < BaseController
    before_action :require_admin_write!, only: %i[create]

    def index
      @users = User.includes(:mission_assignments, :teacher_reviews, :invited_by).order(:role, :name)
    end

    def create
      role = params[:role].to_s.presence_in(%w[teacher viewer]) || "teacher"
      user = User.new(
        name: params[:name],
        email: params[:email],
        role: role,
        specialty: params[:specialty],
        invited_by: current_user,
        password: SecureRandom.hex(16),
        active: true
      )
      user.generate_invitation!
      invite_url = invitation_url(user.invitation_token)
      redirect_to admin_experts_path, notice: "Invitation créée pour #{user.name} (#{user.role_label}). Lien : #{invite_url}"
    rescue ActiveRecord::RecordInvalid => e
      redirect_to admin_experts_path, alert: "Erreur d’invitation : #{e.message}"
    end
  end
end
