module Admin
  class ExpertsController < BaseController
    before_action :require_admin_write!, only: %i[new create]

    def index
      if current_user.admin?
        @applications = ExpertApplication.order(created_at: :desc)
        @beta_signups = BetaSignup.order(created_at: :desc)
      end
      @users = User.includes(:mission_assignments, :teacher_reviews, :invited_by).order(:role, :name)
    end

    def new
      candidate = ExpertApplication.find(params[:application_id]) if params[:application_id]
      @user = User.new(role: "teacher", name: candidate&.name, email: candidate&.email)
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
