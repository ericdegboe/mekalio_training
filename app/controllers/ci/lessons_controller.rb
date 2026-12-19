class Ci::LessonsController < Ci::BaseController
  # The retired catalogue remains reproducible by the regression suite only.
  # No request or family setting can re-enable it in the application.
  HISTORICAL_CATALOGUE_ENABLED = Rails.env.test?

  before_action :require_family!
  before_action :find_child
  before_action :exclude_archived_lessons, except: :show
  rescue_from Ci::Answer::Stale, with: -> { render json: { error: "stale" }, status: :conflict }
  rescue_from Ci::Answer::Invalid, with: -> { head :unprocessable_entity }
  rescue_from Meka::Catalogue::Unavailable, with: -> { head :service_unavailable }

  def show
    session.delete(:ci_unlocked_until)
    @v2_examples = params[:exemples_v2] == "1" && Meka::Examples.available?(@child)
    return render "ci/portal/lesson" if @v2_examples
    return render "ci/portal/empty_catalogue" unless HISTORICAL_CATALOGUE_ENABLED

    if Rails.env.development? && !replay? && %w[mangues fleche].include?(params[:exemple])
      # Preview an existing review card without moving the child's saved cursor.
      code = params[:exemple] == "fleche" ? "M01.8" : "M20.2"
      unit = Ci::Catalog.units("maths").find { |u| u[:code] == code.split(".").first }
      skill = unit[:skills].find { |s| s[:code] == code }
      item = skill[:bank].fetch("IND").first
      workshop = Ci::MathsTools.options(unit: unit, skill: skill, item: item, role: "FREE").first
      @example = { start: { subject: "maths", role: "FREE", label: "Révision", unit: unit[:code], title: unit[:title],
        item: Ci::Catalog.public_item(item, "0") }, workshop: workshop, expected: item[:answer],
        feedback: code == "M01.8" ? "La poire est juste avant l’étoile dans le sens de la flèche." : "Il y a #{item[:answer]} mangues dans le sac." }
    end
    if Rails.env.development? && params[:formats] == "1"
      render "ci/portal/formats", layout: false
    else
      render "ci/portal/lesson"
    end
  end

  def overview
    render json: Ci::Path.overview(@child).merge(demo: Ci::Replay.enabled?(@child), targeted: Ci::TargetedReplay.subjects_for(@child))
  end

  def programme
    programme = Ci::PrimaryProgramme.new(@child)
    render json: { grades: programme.catalogue, passed: programme.passed }
  end

  def check
    render json: Ci::PrimaryProgramme.new(@child).question(params[:unit])
  end

  def check_answer
    render json: Ci::PrimaryProgramme.new(@child).answer(params[:unit], params[:answer])
  end

  def practice
    render json: Ci::PrimaryPractice.new(@child, params[:unit]).current
  end

  def practice_answer
    answer = params[:answer]
    raise Ci::Answer::Invalid unless answer.nil? || answer.is_a?(ActionController::Parameters)
    # The service validates each allowed key and rejects extraneous fields.
    render json: Ci::PrimaryPractice.new(@child, params[:unit]).submit(
      turn: params[:turn], command: params[:command], answer: answer&.to_unsafe_h&.to_h)
  end

  def current
    render json: presentation(path.payload)
  end

  def answer
    gestures = params[:gestures]
    raise Ci::Answer::Invalid unless gestures.nil? || gestures.is_a?(ActionController::Parameters)
    result = Ci::Answer.new(@child, params[:subject], replay: replay?).call(
      turn: params[:turn], answer: params[:answer], gestures: gestures&.to_unsafe_h || {}, help: params[:help] == true, change: params[:change] == true)
    presentation(result.fetch(:next))
    render json: result
  end

  def observe
    attempt = @child.attempts.where(subject: params[:subject]).find(params[:attempt_id])
    position = params[:position]
    attempt.observe!(params[:tool], params[:event], params[:value], position,
      resume: params[:resume] == true, silent: params[:silent] == true)
    speech = Ci::Speech.for_receipt(attempt, position)
    render json: { ok: true, speech: speech }
  end

  def review
    raise Ci::Answer::Invalid if replay?
    @child.with_lock { path.review!(params[:unit]) }
    render json: path.payload
  rescue ArgumentError
    head :conflict
  end

  private

  def exclude_archived_lessons
    return if HISTORICAL_CATALOGUE_ENABLED
    # Only the separate, grade-locked V2 test fixtures may still run locally.
    return if %w[practice practice_answer].include?(action_name) &&
      params[:unit] == Meka::Examples::UNIT && Meka::Examples.available?(@child)

    head :gone
  end

  # Seed expressions belong to the lesson UI. Leave replay payloads untouched.
  def presentation(payload)
    return payload if replay? || !payload[:attempt_id]
    attempt = @child.attempts.find(payload[:attempt_id])
    payload[:retry_state] = if attempt.correct.nil?
      "hint"
    elsif attempt.intervention["partial"].present?
      "partial"
    else
      "retry"
    end
    payload[:previous_number] = attempt.answer if attempt.activity["ui"] == "number"
    payload
  end

  def path
    Ci::Answer.path_class(replay?).new(@child, params[:subject])
  end

  def replay?
    return params[:replay].to_i if %w[2 3 4 5 6 7].include?(params[:replay])
    params[:replay] == "1"
  end

  def find_child
    @child = @family.children.find(params[:id])
  end
end
