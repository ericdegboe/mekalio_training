class Admin::BenchmarksController < Admin::BaseController
  def index
    loader = BenchmarkCiV1Loader.new
    @report = loader.load_report
    @models = @report.fetch("models", [])
    @mobile_models = @report.fetch("mobile_models", [])
    @cloud_models = @report.fetch("cloud_models", [])
    @transparency = @report.fetch("judge_transparency", {})
    @champion = @models.find { |m| m["model_key"] == "mekalio_ci_v1" }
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
    @comparison = loader.load_probe_comparison(@selected_probe_id, league: @league_filter)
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

  def blind_xlsx_path
    BenchmarkCiV1Loader::EXP15_DIR.join("resultats/Mekalio_CI_Benchmark_V1_Calibrage_Humain_30_Aveugle.xlsx")
  end
end
