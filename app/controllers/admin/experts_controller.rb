module Admin
  class ExpertsController < BaseController
    before_action :require_admin_write!, only: %i[new create]

    def index
      @users = User.includes(:mission_assignments, :teacher_reviews, :invited_by).order(:role, :name)
    end

    def new
      @user = User.new(role: "teacher")
    end

    def create
      role = params[:role].to_s.presence_in(%w[teacher viewer]) || "teacher"
      @user = User.new(
        name: params[:name],
        email: params[:email],
        role: role,
        specialty: params[:specialty],
        invited_by: current_user,
        password: SecureRandom.hex(16),
        active: true
      )
      @user.generate_invitation!
      redirect_to admin_experts_path, notice: "Invitation créée pour #{@user.name}. Tu peux copier le lien dans la liste."
    rescue ActiveRecord::RecordInvalid
      render :new, status: :unprocessable_entity
    end
  end
end
