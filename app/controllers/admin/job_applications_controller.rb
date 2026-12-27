module Admin
  class JobApplicationsController < BaseController
    before_action :require_admin_write!

    def index
      @applications = JobApplication.includes(:job_position).order(id: :desc)
      @users = User.select(:email)
      @beta_signups = BetaSignup.order(id: :desc)
    end

    def update
      candidate = JobApplication.find(params[:id])
      candidate.update!(params.expect(job_application: %i[status review_notes]).merge(reviewed_by: current_user))
      redirect_to admin_job_applications_path, notice: "Candidature mise à jour."
    end
  end
end
