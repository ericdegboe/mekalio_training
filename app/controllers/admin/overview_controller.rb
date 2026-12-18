module Admin
  class OverviewController < BaseController
    def index
      @champion = ModelVersion.find_by(status: "champion")
      @leaderboard = ModelVersion.leaderboard.where.not(strict_pass_rate: nil).includes(:dataset_version, :training_run).limit(15)
      @score_duels = BlindDuel.where(code: @leaderboard.filter_map { |model| model.metrics_summary["score_duel_code"] }).index_by(&:code)
      @featured_run = @champion&.training_run
      @datasets = DatasetVersion.includes(:notion, :model_versions).order(frozen_at: :desc)
      @latest_import = ImportBatch.where(status: "completed").recent.first
      @financial_summary = ImportBatch.find_by(bundle_name: "exp17_meka_primary_1_to_2_3_with_costs")&.sync_report&.dig("financial_summary_usd")

      teachers = User.teachers.where(demo_account: false)
      assigned = MissionAssignment.where(user: teachers).sum(:total_items_count)
      submissions = TeacherReview.authentic.submitted
      submitted = submissions.count
      demo_count = TeacherReview.submitted.where(origin: "demo").count
      exercises = Exercise.by_split("train")
      dialogue_count = SimulatedDialogue.count
      ready_count = SimulatedDialogue.ready_for_sft.count
      champion_score = @champion&.strict_pass_rate
      champion_source = @champion&.metrics_summary&.fetch("score_protocol", nil)

      @kpis = [
        { label: "Champion · taux strict", value: champion_score ? "#{champion_score}%" : "—",
          delta: [@champion&.code, champion_source].compact.join(" · "), tone: "text-green" },
        { label: "Situations d’entraînement validées", value: "#{exercises.validated.count} / #{exercises.count}",
          delta: "#{Exercise.ai_benchmarks.count} situations d’évaluation", tone: "text-green" },
        { label: "Data synthétique", value: dialogue_count,
          delta: "#{ready_count} prêts pour l’entraînement", tone: "text-green" },
        { label: "Relectures enseignants", value: submitted,
          delta: "#{helpers.pluralize(teachers.count, "enseignant")} · #{demo_count} avis de démonstration exclus", tone: "text-iris" },
        { label: "Entraînements / modèles", value: "#{TrainingRun.count} / #{ModelVersion.count}",
          delta: "#{DatasetVersion.count} versions de jeux de données", tone: "text-amber" }
      ]
      if @financial_summary.is_a?(Hash) && @financial_summary["grand_total_api_equiv_with_cache_usd"].present?
        total_with_cache = @financial_summary["grand_total_api_equiv_with_cache_usd"].to_f
        total_no_cache = @financial_summary["grand_total_api_equiv_no_cache_usd"]&.to_f
        total_no_cache ||= (@financial_summary["grand_total_direct_paid_usd"].to_f + @financial_summary["grand_total_antigravity_no_cache_usd"].to_f) if @financial_summary["grand_total_antigravity_no_cache_usd"].present?
        fmt_usd = ->(v) { "$#{format('%.2f', v).gsub(/(\d)(?=(\d{3})+\.)/, '\1 ')}" }
        @kpis << {
          label: "Prix",
          value: fmt_usd.call(total_with_cache),
          delta: total_no_cache ? "Sans cache : #{fmt_usd.call(total_no_cache)}" : nil,
          tone: "text-subtle"
        }
      end

      v4 = DatasetVersion.find_by(code: "N01_V4")
      @funnel = [
        { label: "Exercices et cas", value: Exercise.count, rate: "catalogue" },
        { label: "Data synthétique", value: dialogue_count, rate: "#{ready_count} prêts" },
        { label: "Exemples SFT V4", value: v4&.training_examples&.count || 0, rate: "N01 V4" },
        { label: "Avis enseignants", value: submitted, rate: "#{assigned} items assignés" }
      ]
      max_count = [@funnel.map { |row| row[:value] }.max, 1].max
      @funnel.each { |row| row[:h] = 100.0 * row[:value] / max_count }

      @alerts = BlindDuel.where(status: "open", evaluator_type: "teacher_blind").order(:id).map do |duel|
        count = submissions.joins(:blind_duel_item).where(blind_duel_items: { blind_duel_id: duel.id }).count
        { level: "En cours", badge: "badge-iris", title: duel.title, detail: "#{count} avis enseignants reçus." }
      end
    end
  end
end
