# frozen_string_literal: true

module Admin
  # A signed sequence of public actions, never a real pupil or a stored run.
  class SupportPilotsController < BaseController
    layout "support_pilots"
    helper EleveHelper
    Adapter = MekaV2::Pupil::ContractAdapter
    PILOTS = MekaV2::Pupil::AdaptiveSupport::PILOTS

    def show
      return head :forbidden unless current_user.admin?
      response.headers["Cache-Control"] = "private, no-store"
      @pilot = params.fetch(:id, "P06")
      return head :not_found unless PILOTS.key?(@pilot)

      @theme = params[:theme] == "dark" ? "dark" : "light"
      exercise = Adapter.authorized!(PILOTS.fetch(@pilot).first)
      @unit = exercise.curriculum_unit
      @lab_path = admin_support_pilot_path(@pilot, theme: @theme)
      purpose = "atelier/#{current_user.id}/#{exercise.code}/#{exercise.revision}"
      verifier = Rails.application.message_verifier(:support_pilot)
      @events = request.post? ? verifier.verified(params[:trace].to_s, purpose: purpose) : []
      raise Adapter::Invalid unless @events.is_a?(Array)

      @replay = Adapter.new(exercise, Adapter.request_for(exercise).merge("events" => @events), theme: @theme)
      @support = @replay.support
      @study = @support.study
      @task = @support.task
      play if request.post? && !params[:change_theme]
      @board = @support.board
      @submission = @replay.submission
      @decision = @replay.response if @replay.response["etat"] == "decision_support"
      @guidance = [@replay.history.last&.fetch("message_tuteur")].compact
      @lab_trace = verifier.generate(@events, purpose: purpose, expires_in: 2.hours)
    rescue Adapter::Invalid, MekaV2::Pupil::StudyFlow::Stale, MekaV2::Pupil::AdaptiveSupport::Unavailable,
        MekaV2::ReviewEvidence::Invalid, MekaV2::Sources::Unavailable, KeyError
      render plain: "Cette séance est indisponible ou a expiré. Rouvre l’atelier depuis le catalogue.", status: :unprocessable_entity
    end

    private

    def play
      event = if params[:support_action].present?
        { "type" => "geste", "action" => params[:support_action], "valeurs" => [] }
      elsif params[:choix].present?
        { "type" => "decision_support", "choix" => params[:choix], "ref_decision" => params[:ref_decision] }
      else
        answers = params[:answer]
        permitted = @task.fields.map { |field| @task.selection_count(field) ? { field.fetch("id") => [] } : field.fetch("id") }
        fields = answers.is_a?(ActionController::Parameters) ? answers.permit(*permitted).to_h : {}
        @replay.screen.form_event(fields, params[:repere])
      end
      state = @replay.advance(event)
      if state["alerte"]
        flash.now[:alert] = state.fetch("alerte")
        return
      end
      @events << event
      return unless state["etat"] == "tuteur"

      mode = state.dig("tour", "contexte_app", "mode_attendu")
      words = MekaV2::Pupil::PracticeTutor.new(@support).words(mode, @replay.submission.field_verdicts)
      voice = { "type" => "tuteur", "texte" => words.join(" ") }
      @replay.advance(voice)
      @events << voice
    end
  end
end
