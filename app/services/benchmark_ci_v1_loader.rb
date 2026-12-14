require "json"

class BenchmarkCiV1Loader
  EXP15_DIR = Pathname("/Users/ericdegboe/Documents/Projects/Believe/Model_Meka/meka_01/experiences/15_benchmark_ci_v1")
  EXP14_DIR = Pathname("/Users/ericdegboe/Documents/Projects/Believe/Model_Meka/meka_01/experiences/14_fabrique_v4_propre")
  EXP14_RUN = EXP14_DIR.join("resultats_gpu/mekalab-ci-v4-5bef7045")

  MODEL_META = {
    "mekalio_ci_v1" => {
      display_name: "Mekalio CI V1 (Champion)",
      model_id: "gemma-4-E4B-it + LoRA EXP-14",
      family: "Google Gemma + Mekalio LoRA",
      league: "mobile",
      role: "champion",
      size_label: "4B (4-bit)",
      offline: true,
      price_in_1m: 0.0,
      price_out_1m: 0.0,
      thinking_mode: "off"
    },
    "gemma4_e4b_base" => {
      display_name: "Gemma 4 E4B (base sans LoRA)",
      model_id: "unsloth/gemma-4-E4B-it",
      family: "Google Gemma (Open-Weights)",
      league: "mobile",
      role: "baseline",
      size_label: "4B (4-bit)",
      offline: true,
      price_in_1m: 0.0,
      price_out_1m: 0.0,
      thinking_mode: "off"
    },
    "qwen35_9b" => {
      display_name: "Qwen3.5-9B",
      model_id: "unsloth/Qwen3.5-9B",
      family: "Alibaba Qwen (Open-Weights)",
      league: "mobile",
      role: "mobile_open_source",
      size_label: "9B (4-bit)",
      offline: true,
      price_in_1m: 0.0,
      price_out_1m: 0.0,
      thinking_mode: "off"
    },
    "ministral3_8b" => {
      display_name: "Ministral 3 8B",
      model_id: "unsloth/Ministral-3-8B-Instruct-2512",
      family: "Mistral AI (Open-Weights)",
      league: "mobile",
      role: "mobile_open_source",
      size_label: "8B (4-bit)",
      offline: true,
      price_in_1m: 0.0,
      price_out_1m: 0.0,
      thinking_mode: "off"
    },
    "qwen35_4b" => {
      display_name: "Qwen3.5-4B",
      model_id: "unsloth/Qwen3.5-4B",
      family: "Alibaba Qwen (Open-Weights)",
      league: "mobile",
      role: "mobile_open_source",
      size_label: "4B (4-bit)",
      offline: true,
      price_in_1m: 0.0,
      price_out_1m: 0.0,
      thinking_mode: "off"
    },
    "ministral3_3b" => {
      display_name: "Ministral 3 3B",
      model_id: "unsloth/Ministral-3-3B-Instruct-2512",
      family: "Mistral AI (Open-Weights)",
      league: "mobile",
      role: "mobile_open_source",
      size_label: "3B (4-bit)",
      offline: true,
      price_in_1m: 0.0,
      price_out_1m: 0.0,
      thinking_mode: "off"
    },
    "llama32_3b" => {
      display_name: "Llama 3.2 3B Instruct",
      model_id: "unsloth/Llama-3.2-3B-Instruct-bnb-4bit",
      family: "Meta Llama (Open-Weights)",
      league: "mobile",
      role: "mobile_open_source",
      size_label: "3B (4-bit)",
      offline: true,
      price_in_1m: 0.0,
      price_out_1m: 0.0,
      thinking_mode: "off"
    },
    "deepseek_v4_pro" => {
      display_name: "DeepSeek V4 Pro",
      model_id: "deepseek/deepseek-v4-pro",
      family: "DeepSeek (Open-Weights Cloud)",
      league: "cloud",
      role: "open_source_giant",
      size_label: "Géant Cloud (MoE)",
      offline: false,
      price_in_1m: 0.89,
      price_out_1m: 1.51,
      thinking_mode: "off"
    },
    "qwen4_max" => {
      display_name: "Qwen4-Max",
      model_id: "qwen/qwen4-max",
      family: "Alibaba Qwen (Cloud)",
      league: "cloud",
      role: "open_source_giant",
      size_label: "Géant Cloud",
      offline: false,
      price_in_1m: 1.42,
      price_out_1m: 4.27,
      thinking_mode: "off"
    },
    "gpt_5_6_terra" => {
      display_name: "GPT-5.6 Terra",
      model_id: "openai/gpt-5.6-terra",
      family: "OpenAI (Cloud Prod)",
      league: "cloud",
      role: "proprietary_giant",
      size_label: "Géant Cloud",
      offline: false,
      price_in_1m: 2.00,
      price_out_1m: 12.00,
      thinking_mode: "off"
    },
    "claude_sonnet_5_5" => {
      display_name: "Claude Sonnet 5.5",
      model_id: "anthropic/claude-sonnet-5.5",
      family: "Anthropic (Cloud Prod)",
      league: "cloud",
      role: "proprietary_giant",
      size_label: "Géant Cloud",
      offline: false,
      price_in_1m: 2.00,
      price_out_1m: 10.00,
      thinking_mode: "adaptatif léger (~77 tok)",
      same_family_as_judge: true
    }
  }.freeze

  def initialize(exp15_dir: EXP15_DIR)
    @exp15_dir = Pathname(exp15_dir)
  end

  def load_report
    report_path = @exp15_dir.join("resultats/benchmark_ci_v1_complet.json")
    base = report_path.exist? ? JSON.parse(report_path.read(encoding: "UTF-8")) : {}
    judged_by_key = Array(base["models"]).index_by { |m| m["model_key"] }

    rows = MODEL_META.map do |mk, meta|
      if judged_by_key[mk]
        judged_by_key[mk].merge("judged" => true, "league" => meta[:league])
      else
        build_pending_row(mk, meta)
      end
    end

    sort_rows!(rows)
    mobile_rows = rows.select { |r| r["league"] == "mobile" }
    cloud_rows = rows.select { |r| r["league"] == "cloud" }

    {
      "benchmark_code" => base["benchmark_code"] || "MEKALIO-CI-BENCH-V1",
      "generated_at" => base["generated_at"],
      "probe_count" => base["probe_count"] || 180,
      "units_covered" => base["units_covered"] || 45,
      "judge_transparency" => base["judge_transparency"] || {
        "ai_judge_model" => "anthropic/claude-opus-5.5",
        "ai_judge_provider" => "Anthropic",
        "disclosure" => "Évaluation IA unique assurée par Claude Opus 5.5 (hors-famille pour tous les modèles sauf Claude Sonnet 5.5, mentionné en toute transparence). Calibrage humain aveugle sur 30 cas stratifiés.",
        "human_calibration_cases" => 30
      },
      "models" => rows,
      "mobile_models" => mobile_rows,
      "cloud_models" => cloud_rows,
      "judged_count" => rows.count { |r| r["judged"] },
      "total_models" => rows.size,
      "mobile_judged_count" => mobile_rows.count { |r| r["judged"] },
      "mobile_total" => mobile_rows.size,
      "cloud_judged_count" => cloud_rows.count { |r| r["judged"] },
      "cloud_total" => cloud_rows.size
    }
  end

  def list_probes
    path = EXP14_DIR.join("data/evaluation_3_categories.jsonl")
    return [] unless path.exist?
    path.read(encoding: "UTF-8").each_line.filter_map do |ln|
      next if ln.strip.empty?
      pr = JSON.parse(ln)
      {
        "probe_id" => pr["probe_id"],
        "unit" => pr["unit"],
        "scene_id" => pr["scene_id"],
        "category" => pr["category"],
        "mode" => pr["mode"],
        "expected_answer" => pr["expected_answer"],
        "user_prompt" => pr.dig("messages", 1, "content").to_s
      }
    end
  end

  def load_probe_comparison(probe_id, league: "mobile")
    probes = list_probes
    selected = probes.find { |p| p["probe_id"] == probe_id } || probes.first
    return nil unless selected

    pid = selected["probe_id"]
    selected_meta = case league
                    when "cloud"
                      MODEL_META.select { |k, m| m[:league] == "cloud" || k == "mekalio_ci_v1" }
                    when "all"
                      MODEL_META
                    else
                      MODEL_META.select { |_, m| m[:league] == "mobile" }
                    end

    responses = selected_meta.map do |mk, meta|
      pred = find_prediction(mk, pid)
      verdict = find_verdict(mk, pid)
      {
        "model_key" => mk,
        "display_name" => meta[:display_name],
        "league" => meta[:league],
        "role" => meta[:role],
        "size_label" => meta[:size_label],
        "offline" => meta[:offline],
        "prediction" => pred,
        "verdict" => verdict
      }
    end

    { "probe" => selected, "responses" => responses }
  end

  private

  def sort_rows!(rows)
    rows.sort_by! do |r|
      [
        r["judged"] ? 0 : 1,
        -(r["opus55_accepte_pct"] || -1.0),
        -(r["opus55_note_moyenne"] || -1.0),
        -(r["executable_pct"] || -1.0)
      ]
    end
  end

  def build_pending_row(mk, meta)
    inf_path = @exp15_dir.join("predictions", mk, "bilan_inference.json")
    bilan_candidates = [
      @exp15_dir.join("predictions", mk, "bilan_#{mk}.json"),
      @exp15_dir.join("predictions", mk, "bilan_base_e4b.json")
    ]
    local_bilan = bilan_candidates.find(&:exist?)
    row = meta.transform_keys(&:to_s).merge("model_key" => mk, "judged" => false, "n_probes" => 0)
    if inf_path.exist?
      d = JSON.parse(inf_path.read(encoding: "UTF-8"))
      row.merge!(
        "n_probes" => d["n"],
        "executable" => d["executable"],
        "executable_pct" => d["executable_pct"],
        "latence_moyenne_s" => d["latence_moyenne_s"],
        "cost_180_usd" => d["cost_total_usd"],
        "cost_per_10k_usd" => d["cost_per_10k_usd"]
      )
    elsif local_bilan
      d = JSON.parse(local_bilan.read(encoding: "UTF-8"))
      exec_n = d.fetch("matieres", {}).values.sum { |v| v["outil_executable"].to_i }
      cas_n = d["cas_ci_v4"].to_i
      row.merge!(
        "n_probes" => cas_n,
        "executable" => exec_n,
        "executable_pct" => cas_n.positive? ? (100.0 * exec_n / cas_n).round(1) : 0.0,
        "outils_distincts" => d["outils_distincts"],
        "latence_moyenne_s" => d["latence_moyenne_s"],
        "cost_180_usd" => 0.0,
        "cost_per_10k_usd" => 0.0
      )
    end
    row
  end

  def find_prediction(mk, pid)
    p = mk == "mekalio_ci_v1" ? EXP14_RUN.join("predictions.jsonl") : @exp15_dir.join("predictions", mk, "predictions.jsonl")
    return nil unless p.exist?
    p.read(encoding: "UTF-8").each_line do |ln|
      next unless ln.include?(pid)
      rec = JSON.parse(ln)
      return rec if rec["exemple_id"] == pid
    end
    nil
  end

  def find_verdict(mk, pid)
    p = mk == "mekalio_ci_v1" ? EXP14_RUN.join("notation_ci_v4_180_opus55.json") : @exp15_dir.join("predictions", mk, "notation_180_opus55.json")
    return nil unless p.exist?
    data = JSON.parse(p.read(encoding: "UTF-8"))
    Array(data["details"]).find { |x| x["probe_id"] == pid }
  end
end
