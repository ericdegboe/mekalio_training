# frozen_string_literal: true

class Ci::JournalController < Ci::BaseController
  before_action :require_family!, :unlock_journal!
  FILTERS = %i[child_id subject unit kind result exchange stage campaign origin tool errors item_code recall].freeze


  # Each controller supplies its authorized relation before filters or aggregates.
  module Listing
    PAGE_SIZE = 15
    VERDICTS = { "correct" => true, "wrong" => false, "help" => nil }.freeze
    STATUS = { "pending" => "En attente", "received" => "Reçu", "accepted" => "Accepté",
      "rejected" => "Écarté", "error" => "Erreur" }.freeze

    private

    def show_journal(children, admin: false)
      response.headers["Cache-Control"] = "private, no-store"
      response.headers["Referrer-Policy"] = "same-origin"
      response.headers["X-Robots-Tag"] = "noindex"
      @admin_journal = admin
      @journal_path = admin ? admin_ci_journal_path : ci_journal_path
      @filters = params.permit(*Ci::JournalController::FILTERS).to_h.compact_blank
      @children = children.order(:nickname, :id).pluck(:nickname, :id).map do |name, id|
        [admin ? "#{name} · n° #{id}" : name, id.to_s]
      end
      attempts = Ci::Attempt.where(child_id: children.select(:id))
      @units = attempts.distinct.order(:unit).pluck(:unit)
      @states = STATUS
      tool_names = attempts.distinct.pluck(Arel.sql("intervention->'selected'->>'name'")).compact.sort
      @choices = {
        child_id: ["Enfant", @children],
        campaign: ["Parcours", [["Habituel", "course"], ["Relecture guidée", "replay"], ["Dialogue · deux appels", "dialogue"], ["Un seul appel", "combined"], ["Pilote mémoire", "pilot"], ["Mémoire v2", "pilot2"], ["Relecture ciblée", "cible34"], ["Gemma 4 E4B · ciblée", "gemma34"]]],
        stage: ["Phase de MEKA", [["Décision ou validation", "choice"], ["Après affichage", "display"], ["Après geste", "gesture"], ["Reformulation", "repair"]]],
        recall: ["Mémoire", [["Avec rappel", "yes"], ["Atelier conservé", "carry"]]],
        origin: ["Choix de l’atelier", [["MEKA", "meka"], ["Application", "rails"], ["Indice seul", "text"]]],
        tool: ["Atelier", tool_names.map { |name| [name.tr("_", " ").capitalize, name] }],
        errors: ["Erreur n°", (1..4).map { |n| [n.to_s, n.to_s] }],
        subject: ["Matière", Ci::Catalog::SUBJECTS.map { |key, label| [label, key] }],
        unit: ["Niveau", @units],
        kind: ["Étape", Ci::Catalog::KINDS.map { |key, label| [label, key] }],
        result: ["Réponse", [["Juste", "correct"], ["À reprendre", "wrong"], ["Aide demandée", "help"]]],
        exchange: ["Appel à MEKA", [["Avec appel", "yes"], ["Sans appel", "no"]] + STATUS.map { |key, label| [label, key] }]
      }
      attempts = attempts.where(@filters.slice("child_id", "subject", "unit", "kind", "item_code"))
      attempts = attempts.where("intervention ? 'recall'") if @filters[:recall] == "yes"
      attempts = attempts.where("intervention ? 'carry'") if @filters[:recall] == "carry"
      attempts = attempts.where(correct: VERDICTS.fetch(@filters[:result])) if VERDICTS.key?(@filters[:result])
      if Ci::DialogueComparison::MODES.key?(@filters[:campaign])
        @comparison = Ci::DialogueComparison.new(attempts)
      end
      attempts = with_exchange_filter(attempts, @filters[:exchange])
      attempts = attempts.where(campaign: Ci::CombinedReplay::CAMPAIGN) if @filters[:campaign] == "combined"
      attempts = attempts.where(campaign: Ci::GemmaReplay::CAMPAIGN) if @filters[:campaign] == "gemma34"
      attempts = attempts.where(campaign: Ci::TargetedReplay::CAMPAIGN) if @filters[:campaign] == "cible34"
      attempts = attempts.where(campaign: Ci::PilotV2::CAMPAIGN) if @filters[:campaign] == "pilot2"
      attempts = attempts.where(campaign: Ci::PilotReplay::CAMPAIGN) if @filters[:campaign] == "pilot"
      attempts = attempts.where(campaign: Ci::DialogueReplay::CAMPAIGN) if @filters[:campaign] == "dialogue"
      attempts = attempts.where(campaign: nil) if @filters[:campaign] == "course"
      attempts = attempts.where(campaign: Ci::Replay::CAMPAIGN) if @filters[:campaign] == "replay"
      attempts = attempts.where("intervention->>'origin' = ?", @filters[:origin]) if @filters[:origin]
      attempts = attempts.where("intervention->'selected'->>'name' = ?", @filters[:tool]) if @filters[:tool]
      attempts = attempts.where(correct: false).where("activity->>'errors' = ?", @filters[:errors]) if @filters[:errors]
      @workshops = attempts.where.not(intervention: {}).where("intervention->>\x27origin\x27 != \x27text\x27 OR correct IS NOT TRUE").group(Arel.sql("intervention->>'origin'")).count
      @handled = attempts.where.not(outcome: "demonstrated").where("jsonb_array_length(observations) > 1").count
      @scores = attempts.group(:correct).count
      @total = @scores.values.sum
      calls = Ci::Exchange.where(attempt_id: attempts.select(:id))
      @calls = calls.group(:status).count
      @speech_stats = calls.where(stage: "speech").group(:status).count
      @repairs = calls.where(stage: "repair").group(:status).count
      @reactions = calls.where(stage: "speech").where("position > 0").count
      @pages = [1, (@total.to_f / PAGE_SIZE).ceil].max
      @page = params[:page].to_s.to_i.clamp(1, @pages)
      @attempts = attempts.order(id: :desc).offset((@page - 1) * PAGE_SIZE).limit(PAGE_SIZE)
        .preload(:child, :exchanges).to_a
      ids = @attempts.filter_map { |a| a.activity["exchange_id"] }
      @shared = Ci::Exchange.where(id: ids, attempt_id: Ci::Attempt.where(child_id: children.select(:id)).select(:id)).index_by(&:id)
      @replies = (@attempts.flat_map(&:exchanges) + @shared.values).to_h { |call| [call.id, reply_text(call)] }
      # Avoid reading entire courses and assessments for every page.
      @versions = CurriculumUnitVersion.where(id: @attempts.map(&:curriculum_unit_version_id).compact)
        .select(:id, :title, :version_number, :content_sha256).index_by(&:id)
      render "ci/journal/index"
    end

    def reply_text(call)
      return unless call.response_body.present?
      body = JSON.parse(call.response_body)
      message = body["message"] if body.is_a?(Hash)
      message["content"] if message.is_a?(Hash) && message["content"].is_a?(String)
    rescue JSON::ParserError
      nil
    end

    def with_exchange_filter(scope, filter)
      calls = case @filters[:stage]
      when "repair" then Ci::Exchange.where(stage: "repair")
      when "choice" then Ci::Exchange.where(stage: "choice")
      when "display" then Ci::Exchange.where(stage: "speech", position: 0)
      when "gesture" then Ci::Exchange.where(stage: "speech").where("position > 0")
      else Ci::Exchange.all
      end
      return scope.where.not(id: calls.select(:attempt_id)) if filter == "no"
      return scope if @filters[:stage].blank? && filter != "yes" && !STATUS.key?(filter)
      calls = calls.where(status: filter) if STATUS.key?(filter)
      scope.where(id: calls.select(:attempt_id))
    end
  end

  include Listing

  def index
    show_journal(@family.children)
  end

  private

  def unlock_journal!
    return if parent_unlocked?
    filters = params.permit(*FILTERS).to_h.compact_blank
    session[:ci_return_filters] = filters if filters.present? && filters.to_query.bytesize < 700
    redirect_to ci_parent_path
  end
end
