class LabController < ApplicationController
  add_flash_types :submission_notice, :submission_alert
  before_action :load_contact
  rate_limit to: 5, within: 10.minutes, only: :apply,
    with: -> { redirect_to experts_path, submission_alert: "Trop de tentatives. Réessayez dans dix minutes." }
  rate_limit to: 5, within: 10.minutes, only: :join_beta, name: "beta",
    with: -> { redirect_to beta_path(anchor: "inscription"), submission_alert: "Trop de tentatives. Réessayez dans dix minutes." }
  rate_limit to: 5, within: 10.minutes, only: :create_contact_message, name: "contact",
    with: -> { redirect_to contact_path, submission_alert: "Trop de tentatives. Réessayez dans dix minutes." }

  def show
    @latest = Publication.published.includes(:category).limit(3)
  end

  def blog
    @articles = Publication.published.includes(:category)
    return if params[:categorie].blank?

    category = PublicationCategory.find { |entry| entry.name.parameterize == params[:categorie] }
    raise ActiveRecord::RecordNotFound unless category
    @articles = @articles.where(category: category)
  end

  def article
    @publication = Publication.published.includes(:category).find_by!(slug: params[:slug])
    @related = Publication.published.includes(:category).where.not(id: @publication.id).reorder(nil)
      .in_order_of(:category_id, [ @publication.category_id ], filter: false)
      .order(published_at: :desc, id: :desc).limit(3)
    render "press/article"
  end

  def model
    redirect_to helpers.primary_model_path
  end

  def konibench
    @results = JSON.parse(Rails.public_path.join("lab/konibench-primary-v1-1.json").read)
    @methodology_slug = Publication.published.where(slug: Publication::KONIBENCH_SLUG).pick(:slug)
    render :konibench_experience
  end

  def experts
    @positions = JobPosition.advertised.order(:id)
  end

  def expert_position
    @application = JobApplication.new(job_position: JobPosition.advertised.find_by!(slug: params[:position]))
  end

  def beta
    @signup = BetaSignup.new
  end

  def contact
    @message = ContactMessage.new
    @message.subject = "KoniBench Primary v1.1" if %w[konibench mekabench].include?(params[:source])
  end

  def create_contact_message
    @message = ContactMessage.new(params.expect(contact_message: %i[name email subject body]))
    if @message.save
      redirect_to contact_path, status: :see_other, submission_notice: "Merci, votre message a bien été transmis à l’équipe de MeKalio."
    else
      render :contact, status: :unprocessable_entity
    end
  end

  def join_beta
    @signup = BetaSignup.new(params.expect(beta_signup: [
      :first_name, :email, :phone, :country, { profiles: [] }
    ]))
    return render :beta, status: :unprocessable_entity unless @signup.save

    confirm_beta_signup
  rescue ActiveRecord::RecordNotUnique
    confirm_beta_signup
  end

  def apply
    @application = JobApplication.new(params.expect(job_application: [
      :position, :first_name, :last_name, :email, :phone, :country, :experience,
      { sectors: [], subjects: [], grades: [] }
    ]))
    raise ActiveRecord::RecordNotFound unless @application.job_position

    @application.assign_attributes(sectors: [], subjects: [], grades: []) unless @application.teacher?
    if @application.save
      confirm_receipt
    else
      render :expert_position, status: :unprocessable_entity
    end
  rescue ActiveRecord::RecordNotUnique
    # A repeat submission must neither disclose nor replace the original.
    confirm_receipt
  end

  private

  def load_contact
    @contact_email = ENV["MEKA_LAB_CONTACT_EMAIL"].presence
    @legal_url = ENV["MEKA_LAB_LEGAL_URL"].presence
  end

  def confirm_receipt
    redirect_to expert_position_path(@application.position, anchor: "candidature"), status: :see_other,
      submission_notice: "Merci pour votre candidature. Nous vous contacterons si votre profil est retenu. Pour chaque offre, nous conservons le premier envoi par adresse e-mail."
  end

  def confirm_beta_signup
    redirect_to beta_path(anchor: "inscription"), status: :see_other,
      submission_notice: "Merci pour votre inscription à la bêta de MEKA Primary 1. Nous vous contacterons par e-mail lorsqu’une place sera disponible."
  end
end
