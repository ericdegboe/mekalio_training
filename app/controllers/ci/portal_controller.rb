class Ci::PortalController < Ci::BaseController
  before_action :require_family!, except: %i[index register signup login]
  before_action :require_parent!, only: %i[create_child set_grade]
  rate_limit to: 15, within: 2.minutes, only: %i[signup login unlock],
    with: -> { redirect_to ci_root_path, alert: "Patiente deux minutes avant de réessayer." }

  def index
    @family = Ci::Family.find_by(id: session[:ci_family_id])
  end

  def register
  end

  def signup
    if Rails.env.production?
      code = ENV["CI_INVITATION"]
      unless code.present? && ActiveSupport::SecurityUtils.secure_compare(params[:invitation].to_s, code)
        return redirect_to ci_inscription_path, alert: "Vérifie ton code d’invitation."
      end
    end
    family = Ci::Family.new(email: params[:email], password: params[:password],
      demonstration: !Rails.env.production? && params[:demo] == "1",
      consented_at: params[:consent] == "1" ? Time.current : nil)
    if family.save
      sign_in(family)
    else
      flash.now[:alert] = "Vérifie l’adresse, le mot de passe et ton accord. Si tu as déjà un compte, connecte-toi."
      render :register, status: :unprocessable_entity
    end
  rescue ActiveRecord::RecordNotUnique
    redirect_to ci_root_path, alert: "Cette adresse est déjà inscrite."
  end

  def login
    family = Ci::Family.authenticate_by(email: params[:email].to_s.strip.downcase, password: params[:password].to_s)
    return sign_in(family) if family
    redirect_to ci_root_path, alert: "Adresse ou mot de passe incorrect."
  end

  def logout
    session.delete(:ci_family_id)
    session.delete(:ci_return_filters)
    session.delete(:ci_unlocked_until)
    redirect_to ci_root_path, status: :see_other
  end

  def unlock
    if @family.authenticate(params[:password].to_s)
      session[:ci_unlocked_until] = 30.minutes.from_now.to_i
      filters = session.delete(:ci_return_filters)
      redirect_to filters.present? ? ci_journal_path(filters) : ci_parent_path
    else
      redirect_to ci_parent_path, alert: "Mot de passe incorrect."
    end
  end

  def parent
    return unless parent_unlocked?
    @reports = @family.children.order(:id).map do |child|
      programme = Ci::PrimaryProgramme.new(child)
      Ci::Path.overview(child).merge(grade: programme.highest, passed: programme.passed, placed: child.progress.dig("primary", "start").present?)
    end
    @counts = @family.attempts.group(:child_id).count
    @memory = {}
    @family.children.each do |child|
      Ci::Catalog::SUBJECTS.each_key do |subject|
        @memory[[child.id, subject]] = Ci::Memory.new(child, subject).stats
        if Ci::Replay.enabled?(child)
          { "replay" => Ci::Replay::CAMPAIGN, "pilot" => Ci::PilotReplay::CAMPAIGN, "pilot2" => Ci::PilotV2::CAMPAIGN, **Ci::DialogueComparison::MODES }.each do |mode, campaign|
            @memory[[child.id, subject, mode]] = Ci::Memory.new(child, subject, campaign: campaign).stats
          end
        end
      end
    end
  end

  def create_child
    child = @family.children.new(nickname: params[:nickname], avatar: params[:avatar])
    grade = params.fetch(:grade, "CI")
    return redirect_to(ci_root_path, alert: "Choisis une classe du primaire.") unless Ci::PrimaryProgramme::GRADES.key?(grade)
    child.progress = { "primary" => { "start" => grade, "unlocked" => grade } } if params.key?(:grade)
    return redirect_to(ci_root_path, status: :see_other) if child.save
    invalid_nickname
  rescue ActiveRecord::RecordNotUnique
    invalid_nickname
  end

  def set_grade
    child = @family.children.find(params[:id])
    grade = params[:grade]
    child.with_lock do
      order = Ci::PrimaryProgramme::GRADES.keys
      primary = Ci::PrimaryProgramme.new(child)
      if !child.progress.dig("primary", "start") && order.include?(grade) && order.index(grade) >= order.index(primary.highest)
        state = child.progress.fetch("primary", {}).merge("start" => grade, "unlocked" => grade)
        child.update!(progress: child.progress.merge("primary" => state))
      end
    end
    redirect_to ci_parent_path, status: :see_other
  end

  private

  def invalid_nickname
    redirect_to ci_root_path, alert: "Choisis un autre surnom de 1 à 24 caractères."
  end

  def sign_in(family)
    session.delete(:ci_return_filters)
    session[:ci_family_id] = family.id
    session[:ci_unlocked_until] = 30.minutes.from_now.to_i
    redirect_to ci_root_path, status: :see_other
  end
end
