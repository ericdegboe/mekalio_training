class Ci::LessonsController < Ci::BaseController
  before_action :require_family!
  before_action :find_child
  rescue_from Ci::Answer::Stale, with: -> { render json: { error: "stale" }, status: :conflict }
  rescue_from Ci::Answer::Invalid, with: -> { head :unprocessable_entity }

  def show
    session.delete(:ci_unlocked_until)
    render "ci/portal/lesson"
  end

  def overview
    render json: Ci::Path.overview(@child).merge(demo: Ci::Replay.enabled?(@child), targeted: Ci::TargetedReplay.subjects_for(@child))
  end

  def current
    render json: path.payload
  end

  def answer
    gestures = params[:gestures]
    raise Ci::Answer::Invalid unless gestures.nil? || gestures.is_a?(ActionController::Parameters)
    render json: Ci::Answer.new(@child, params[:subject], replay: replay?).call(
      turn: params[:turn], answer: params[:answer], gestures: gestures&.to_unsafe_h || {}, help: params[:help] == true, change: params[:change] == true)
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
