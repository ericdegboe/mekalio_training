class LabController < ApplicationController
  before_action :return_to_workspace
  before_action :load_contact
  rate_limit to: 5, within: 10.minutes, only: :apply,
    with: -> { redirect_to experts_path, alert: "Trop de tentatives. Réessayez dans dix minutes." }
  rate_limit to: 5, within: 10.minutes, only: :join_beta, name: "beta",
    with: -> { redirect_to beta_path(anchor: "inscription"), alert: "Trop de tentatives. Réessayez dans dix minutes." }
  rate_limit to: 5, within: 10.minutes, only: :create_contact_message, name: "contact",
    with: -> { redirect_to contact_path, alert: "Trop de tentatives. Réessayez dans dix minutes." }

  def show
  end

  def model
  end

  def konibench
    @results = JSON.parse(Rails.public_path.join("lab/konibench-primary-v1.json").read)
  end

  def experts
  end

  def expert_position
    raise ActiveRecord::RecordNotFound unless ExpertApplication::POSITIONS.key?(params[:position])

    @application = ExpertApplication.new(position: params[:position])
  end

  def beta
    @signup = BetaSignup.new
    @signup.model_key = BetaSignup::MODELS.keys.first if BetaSignup::MODELS.one?
  end

  def contact
    @message = ContactMessage.new
    @message.subject = "KoniBench Primary v1.0" if %w[konibench mekabench].include?(params[:source])
  end

  def create_contact_message
    @message = ContactMessage.new(params.expect(contact_message: %i[name email subject body]))
    if @message.save
      redirect_to contact_path, status: :see_other, notice: "Merci, votre message a bien été transmis à l’équipe de MeKalio."
    else
      render :contact, status: :unprocessable_entity
    end
  end

  def join_beta
    @signup = BetaSignup.new(params.expect(beta_signup: [
      :model_key, :first_name, :email, :phone, :country, :interests, { profiles: [] }
    ]))
    return render :beta, status: :unprocessable_entity unless @signup.save

    confirm_beta_signup
  rescue ActiveRecord::RecordNotUnique
    confirm_beta_signup
  end

  def apply
    @application = ExpertApplication.new(params.expect(expert_application: [
      :position, :first_name, :last_name, :email, :phone, :country, :experience,
      { sectors: [], subjects: [], grades: [] }
    ]))
    raise ActiveRecord::RecordNotFound unless ExpertApplication::POSITIONS.key?(@application.position)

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

  def return_to_workspace
    redirect_to(current_user.can_access_admin_space? ? admin_root_path : expert_root_path) if logged_in?
  end

  def confirm_receipt
    redirect_to expert_position_path(@application.position, anchor: "candidature"), status: :see_other,
      notice: "Merci pour votre candidature. Nous vous contacterons si votre profil est retenu. Pour chaque offre, nous conservons le premier envoi par adresse e-mail."
  end

  def confirm_beta_signup
    redirect_to beta_path(anchor: "inscription"), status: :see_other,
      notice: "Merci pour votre inscription à la bêta de #{@signup.model_label}. Nous vous contacterons par e-mail lorsqu’une place sera disponible."
  end
end
