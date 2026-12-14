require "test_helper"

class AdminBenchmarksTest < ActionDispatch::IntegrationTest
  test "admin can view the Benchmark CI comparison page" do
    admin = User.create!(
      name: "Admin Benchmark",
      email: "bench-admin@example.invalid",
      role: "admin",
      password: "password123"
    )
    post login_path, params: { email: admin.email, password: "password123" }
    get admin_benchmarks_path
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
  end

  test "admin can filter probe comparison by subject and download blind calibration workbook" do
    admin = User.create!(
      name: "Admin Benchmark 2",
      email: "bench-admin-2@example.invalid",
      role: "admin",
      password: "password123"
    )
    post login_path, params: { email: admin.email, password: "password123" }
    get admin_benchmarks_path, params: { subject: "lecture" }
    assert_response :success
    assert_includes response.body, "EV14-L01"

    get admin_benchmark_blind_calibration_path
    assert_response :success
    assert_equal "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", response.media_type
  end
end
