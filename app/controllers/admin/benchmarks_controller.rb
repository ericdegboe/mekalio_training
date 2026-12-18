class Admin::BenchmarksController < Admin::BaseController
  BENCHMARKS = %w[konibench_v1_1 mekabench_v1 ci_v1].freeze

  def index
    @benchmark_key = resolve_benchmark_key
    @benchmark_tabs = [
      {
        key: "konibench_v1_1",
        title: "KoniBench Étage 2 v1.1",
        meta: "170 sondes · Hybride [APP] · 7 LoRA"
      },
      {
        key: "mekabench_v1",
        title: "MekaBench-Primary v1.0",
        meta: "300 sondes + 50 Photos · Autonome · 7 LoRA"
      },
      {
        key: "ci_v1",
        title: "Benchmark CI V1",
        meta: "180 sondes · JSON 6 clés · 2 LoRA"
      }
    ]

    case @benchmark_key
    when "konibench_v1_1"
      load_konibench_page
    when "mekabench_v1"
      load_mekabench_page
    when "ci_v1"
      load_ci_v1_page
    end

    model_codes = Array(@report["lora_options"]).filter_map { |o| o["model_code"] }.uniq
    @models_by_code = model_codes.any? ? ModelVersion.where(code: model_codes).index_by(&:code) : {}
  end

  def blind_calibration
    path = blind_xlsx_path
    return head(:not_found) unless path.exist?

    send_file path,
      filename: path.basename.to_s,
      type: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
      disposition: "attachment"
  end

  private

  def resolve_benchmark_key
    return params[:benchmark] if BENCHMARKS.include?(params[:benchmark])
    if params[:subject].present? || params[:probe].to_s.start_with?("EV14-")
      return "ci_v1"
    end
    "konibench_v1_1"
  end

  def load_konibench_page
    loader = KoniBenchLoader.new
    @report = loader.load_konibench(active_lora: params[:lora].presence || "meka_primary2_3")
    @active_lora = @report["active_lora"]
    @selected_lora = @report["selected_lora"]
    @baseline = @report["baseline"]
    @all_models = @report.fetch("all_models", [])
    @mobile_models = @report.fetch("mobile_models", [])
    @cloud_models = @report.fetch("cloud_models", [])
    @transparency = @report.fetch("transparency", {})

    all_probes = loader.list_kb2_probes
    @bloc_filter = %w[A B C D].include?(params[:bloc]) ? params[:bloc] : nil
    @disc_filter = %w[MATH LECTURE PENSEE_CRITIQUE].include?(params[:discipline]) ? params[:discipline] : nil
    @league_filter = %w[mobile cloud meka all].include?(params[:league]) ? params[:league] : "mobile"

    @kb_probes = all_probes.select do |p|
      bloc_ok = @bloc_filter.nil? || p["bloc"].to_s.start_with?("#{@bloc_filter}_")
      disc_ok = @disc_filter.nil? || p["discipline"] == @disc_filter
      bloc_ok && disc_ok
    end
    requested = params[:probe].presence
    @selected_probe_id = if requested && @kb_probes.any? { |p| p["probe_id"] == requested }
                           requested
                         else
                           (@kb_probes.first && @kb_probes.first["probe_id"]) || "KB2-A-001"
                         end
    @kb_comparison = loader.load_kb2_probe_comparison(
      @selected_probe_id,
      active_lora: @active_lora,
      league: @league_filter
    )
  end

  def load_mekabench_page
    loader = KoniBenchLoader.new
    @report = loader.load_mekabench(active_lora: params[:lora].presence || "meka_1_1_dpo_off")
    @active_lora = @report["active_lora"]
    @selected_lora = @report["selected_lora"]
    @baseline = @report["baseline"]
    @all_models = @report.fetch("all_models", [])
    @mobile_models = @report.fetch("mobile_models", [])
    @cloud_models = @report.fetch("cloud_models", [])
    @transparency = @report.fetch("transparency", {})
  end

  def load_ci_v1_page
    loader = BenchmarkCiV1Loader.new
    @report = loader.load_report(active_lora: params[:lora].presence || "mekalio_ci_v1")
    @active_lora = @report["active_lora"]
    @selected_lora = @report["selected_lora"]
    @models = @report.fetch("models", [])
    @mobile_models = @report.fetch("mobile_models", [])
    @cloud_models = @report.fetch("cloud_models", [])
    @transparency = @report.fetch("judge_transparency", {})
    @champion = @selected_lora || @models.find { |m| m["model_key"] == "mekalio_ci_v1" }
    @baseline = @models.find { |m| m["model_key"] == "gemma4_e4b_base" }
    @blind_xlsx_ready = blind_xlsx_path.exist?

    all_probes = loader.list_probes
    @subject_filter = params[:subject].presence
    @league_filter = %w[mobile cloud all].include?(params[:league]) ? params[:league] : "mobile"
    @probes = case @subject_filter
              when "maths" then all_probes.select { |p| p["unit"].start_with?("M") }
              when "lecture" then all_probes.select { |p| p["unit"].start_with?("L") }
              when "pensee_critique" then all_probes.select { |p| p["unit"].start_with?("PC") }
              else all_probes
              end
    requested = params[:probe].presence
    @selected_probe_id = if requested && @probes.any? { |p| p["probe_id"] == requested }
                           requested
                         else
                           (@probes.first && @probes.first["probe_id"]) || "EV14-M19-DIAG-E01A"
                         end
    @comparison = loader.load_probe_comparison(
      @selected_probe_id,
      league: @league_filter,
      active_lora: @active_lora == "all_meka" ? "mekalio_ci_v1" : @active_lora
    )
  end

  def blind_xlsx_path
    BenchmarkCiV1Loader::EXP15_DIR.join("resultats/Mekalio_CI_Benchmark_V1_Calibrage_Humain_30_Aveugle.xlsx")
  end
end
