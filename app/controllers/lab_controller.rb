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
    @application = ExpertApplication.new
  end

  def beta
    @signup = BetaSignup.new
  end

  def contact
    @message = ContactMessage.new
    @message.subject = "KoniBench Primary v1.0" if %w[konibench mekabench].include?(params[:source])
  end

  def create_contact_message
    @message = ContactMessage.new(params.expect(contact_message: %i[name email subject body]))
    if @message.save
      redirect_to contact_path, status: :see_other, notice: "Merci, votre message a bien été transmis à l’équipe de Meka Lab."
    else
      render :contact, status: :unprocessable_entity
    end
  end

  def join_beta
    @signup = BetaSignup.new(params.expect(beta_signup: [
      :first_name, :email, :phone, :country, :interests, { profiles: [] }
    ]))
    return render :beta, status: :unprocessable_entity unless @signup.save

    confirm_beta_signup
  rescue ActiveRecord::RecordNotUnique
    confirm_beta_signup
  end

  def apply
    @application = ExpertApplication.new(params.expect(expert_application: [
      :first_name, :last_name, :email, :phone, :country, :experience,
      { sectors: [], subjects: [], grades: [] }
    ]))
    if @application.save
      confirm_receipt
    else
      render :experts, status: :unprocessable_entity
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
    redirect_to experts_path(anchor: "candidature"), status: :see_other,
      notice: "Merci pour votre candidature. Nous vous contacterons lorsqu’une mission correspondra à votre profil. Seul le premier envoi par adresse est conservé."
  end

  def confirm_beta_signup
    redirect_to beta_path(anchor: "inscription"), status: :see_other,
      notice: "Merci pour votre inscription. Nous vous contacterons par e-mail lorsqu’une place sera disponible."
  end
end
