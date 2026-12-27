require "test_helper"

class AdminBenchmarksTest < ActionDispatch::IntegrationTest
  setup do
    @admin = User.create!(
      name: "Admin Benchmark",
      email: "bench-admin@example.invalid",
      role: "admin",
      password: "password123"
    )
    post login_path, params: { email: @admin.email, password: "password123" }
  end

  test "admin sees KoniBench Etage 2 v1.1 by default and can switch active LoRA with dynamic rank" do
    get admin_benchmarks_path
    assert_response :success
    assert_includes response.body, "KoniBench Étage 2 v1.1"
    assert_includes response.body, "MekaBench-Primary v1.0"
    assert_includes response.body, "Benchmark CI V1"
    assert_includes response.body, "MEKA Primary 2.3 (ep 2.0 · Champion Bêta 1)"
    assert_includes response.body, "GPT-6.2 Sol"
    assert_includes response.body, "Claude Sonnet 5.5"
    assert_includes response.body, "Gemma 4 E4B (base sans LoRA)"
    assert_includes response.body, "65.3%"
    assert_match %r{Rang Global</div>\s*<div[^>]*>#8\s*<span[^>]*>/ 15</span>}, response.body
    assert_match %r{Rang Mobile</div>\s*<div[^>]*>#1\s*<span[^>]*>/ 6</span>}, response.body

    # Switch to MEKA Primary 2.1 -> rank dynamically moves to #6 Global and #1 Mobile
    get admin_benchmarks_path, params: { benchmark: "konibench_v1_1", lora: "meka_primary2_1" }
    assert_response :success
    assert_includes response.body, "MEKA Primary 2.1 (Plan B · Co-finaliste)"
    assert_includes response.body, "67.1%"
    assert_match %r{Rang Global</div>\s*<div[^>]*>#6\s*<span[^>]*>/ 15</span>}, response.body

    # Switch to MEKA Primary 1.1 -> rank dynamically drops to #10 Global
    get admin_benchmarks_path, params: { benchmark: "konibench_v1_1", lora: "meka_primary1" }
    assert_response :success
    assert_includes response.body, "48.8%"
    assert_match %r{Rang Global</div>\s*<div[^>]*>#10\s*<span[^>]*>/ 15</span>}, response.body

    # Switch to all_meka comparison mode + inspect Bloc D probe
    get admin_benchmarks_path, params: { benchmark: "konibench_v1_1", lora: "all_meka", bloc: "D", league: "meka" }
    assert_response :success
    assert_includes response.body, "7 LoRA"
    assert_includes response.body, "KB2-D-"
  end

  test "admin can view MekaBench-Primary v1.0 and switch between MEKA 1.0 to 1.2 LoRAs" do
    get admin_benchmarks_path, params: { benchmark: "mekabench_v1", lora: "meka_1_1_dpo_off" }
    assert_response :success
    assert_includes response.body, "MEKABENCH-PRIMARY-V1.0"
    assert_includes response.body, "MEKA Primary 1.1 DPO (think=off"
    assert_includes response.body, "60.4%"
    assert_includes response.body, "#2"

    get admin_benchmarks_path, params: { benchmark: "mekabench_v1", lora: "meka_1_2_dpo_on" }
    assert_response :success
    assert_includes response.body, "53.8%"
    assert_includes response.body, "#3"
  end

  test "admin can view Benchmark CI V1, switch LoRA to EXP-15, filter probes, and download blind calibration workbook" do
    get admin_benchmarks_path, params: { benchmark: "ci_v1" }
    assert_response :success
    assert_includes response.body, "Benchmark CI V1"
    assert_includes response.body, "Ligue 1 — Modèles Mobile"
    assert_includes response.body, "Ligue 2 — Plafond Géants Cloud"
    assert_includes response.body, "Mobile : 7/7 notés"
    assert_includes response.body, "Cloud : 4/4 notés"
    assert_includes response.body, "Mekalio CI V1 (Champion)"
    assert_includes response.body, "Qwen4-Max"
    assert_includes response.body, "Gemma 4 E4B (base sans LoRA)"
    assert_includes response.body, "Ministral 3 8B"
    assert_includes response.body, "Qwen3.5-9B"
    assert_includes response.body, "Llama 3.2 3B Instruct"
    assert_includes response.body, "Gain pur LoRA"
    assert_includes response.body, "Transparence du jury"

    get admin_benchmarks_path, params: { benchmark: "ci_v1", lora: "exp15_fusion" }
    assert_response :success
    assert_includes response.body, "EXP-15 Fusionné"
    assert_includes response.body, "60.0%"

    get admin_benchmarks_path, params: { subject: "lecture" }
    assert_response :success
    assert_includes response.body, "EV14-L01"

    get admin_benchmark_blind_calibration_path
    assert_response :success
    assert_equal "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", response.media_type
  end

  test "overview displays Prix KPI with cached and uncached totals" do
    ImportBatch.create!(
      user: @admin,
      bundle_name: "exp17_meka_primary_1_to_2_3_with_costs",
      source: "cli_rake",
      status: "completed",
      imported_at: Time.current,
      sync_report: {
        "financial_summary_usd" => {
          "grand_total_direct_paid_usd" => 522.82,
          "grand_total_api_equiv_with_cache_usd" => 1417.99,
          "grand_total_api_equiv_no_cache_usd" => 4421.72
        }
      }
    )

    get admin_root_path
    assert_response :success
    assert_match %r{<div class="kpi-cell">\s*<div class="kpi-label">Prix</div>\s*<div class="kpi-row">\s*<div class="kpi-value">\$1 417\.99</div>\s*</div>\s*<div class="kpi-delta text-subtle">Sans cache : \$4 421\.72</div>\s*</div>}, response.body
  end
end
