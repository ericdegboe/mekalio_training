require "json"

class KoniBenchLoader
  EXP17_DIR = Pathname("/Users/ericdegboe/Documents/Projects/Believe/Model_Meka/meka_01/experiences/17_meka_primary_1")
  KB2_DIR = EXP17_DIR.join("konibench_primary/etage2")
  KB2_RUNS = KB2_DIR.join("runs")

  # 11 modèles de référence fixes (scores immuables) sur KoniBench Étage 2 v1.1 (170 sondes)
  KB2_REFERENCE_MODELS = {
    "gpt_6_2_sol" => {
      tag: "v1_1_gpt_6_2_sol", display_name: "GPT-6.2 Sol", model_id: "openai/gpt-6.2-sol",
      league: "cloud", role: "proprietary_giant", size_label: "Frontier Cloud", offline: false,
      same_family_as_judge: true
    },
    "claude_sonnet_5_5" => {
      tag: "v1_1_claude_sonnet_5_5", display_name: "Claude Sonnet 5.5", model_id: "anthropic/claude-sonnet-5.5",
      league: "cloud", role: "proprietary_giant", size_label: "Frontier Cloud", offline: false
    },
    "mistral_5_flash" => {
      tag: "v1_1_mistral_5_flash", display_name: "Mistral 5 Flash (OW)", model_id: "mistralai/mistral-5-flash",
      league: "cloud", role: "open_source_giant", size_label: "422B/24B MoE", offline: false
    },
    "qwen4_max" => {
      tag: "v1_1_qwen4_max", display_name: "Qwen4-Max (OW)", model_id: "qwen/qwen4-max",
      league: "cloud", role: "open_source_giant", size_label: "Open-Weights Cloud", offline: false
    },
    "mistral_5_nano" => {
      tag: "v1_1_mistral_5_nano", display_name: "Mistral 5 Nano (OW)", model_id: "mistralai/mistral-5-nano",
      league: "cloud", role: "open_source_giant", size_label: "95B/6.7B MoE", offline: false
    },
    "gemini_3_5_flash" => {
      tag: "v1_1_gemini_3_5_flash", display_name: "Gemini 3.5 Flash", model_id: "google/gemini-3.5-flash",
      league: "cloud", role: "proprietary_giant", size_label: "Cloud Flash", offline: false
    },
    "mistral_medium_3_5" => {
      tag: "v1_1_mistral_medium_3_5", display_name: "Mistral Medium 3.5", model_id: "mistralai/mistral-medium-3.5",
      league: "cloud", role: "proprietary_giant", size_label: "Cloud Medium", offline: false
    },
    "deepseek_v4_1_flash" => {
      tag: "v1_1_deepseek_v4_1_flash", display_name: "DeepSeek V4.1 Flash", model_id: "deepseek/deepseek-v4.1-flash",
      league: "cloud", role: "open_source_giant", size_label: "Open-Weights Cloud", offline: false
    },
    "qwen3_5_plus" => {
      tag: "v1_1_qwen3_5_plus", display_name: "Qwen 3.5 Plus", model_id: "qwen/qwen3.5-plus",
      league: "cloud", role: "open_source_giant", size_label: "Cloud Plus", offline: false
    },
    "gemma4_e4b" => {
      tag: "v1_1_gemma4_e4b", display_name: "Gemma 4 E4B (base sans LoRA)", model_id: "gemma4:e4b",
      league: "mobile", role: "baseline", size_label: "4B (Q4)", offline: true
    },
    "gemma4_e2b" => {
      tag: "v1_1_gemma4_e2b", display_name: "Gemma 4 E2B (base)", model_id: "gemma4:e2b",
      league: "mobile", role: "mobile_open_source", size_label: "2B (Q4)", offline: true
    },
    "qwen35_4b" => {
      tag: "v1_1_qwen3.5_4b", display_name: "Qwen 3.5 4B", model_id: "qwen3.5:4b",
      league: "mobile", role: "mobile_open_source", size_label: "4B (Q4)", offline: true
    },
    "llama32_3b" => {
      tag: "v1_1_llama3.2_3b", display_name: "Llama 3.2 3B", model_id: "llama3.2:3b",
      league: "mobile", role: "mobile_open_source", size_label: "3B (Q4)", offline: true
    },
    "ministral3_3b" => {
      tag: "v1_1_ministral_3_3b", display_name: "Ministral 3 3B", model_id: "ministral-3:3b",
      league: "mobile", role: "mobile_open_source", size_label: "3B (Q4)", offline: true
    }
  }.freeze

  # 7 versions LoRA MEKA sélectionnables sur KoniBench Étage 2 v1.1
  KB2_MEKA_LORAS = {
    "meka_primary2_3" => {
      tag: "meka_primary2_3_v1_1", model_code: "MEKA-PRIMARY-2-3",
      display_name: "MEKA Primary 2.3 (ep 2.0 · Champion Bêta 1)", model_id: "meka-primary2-3 (Gemma 4 E4B LoRA r32)",
      status: "champion", size_label: "4B (Q4_K_M)"
    },
    "meka_primary2_3_ep15" => {
      tag: "meka_primary2_3_ep15_v1_1", model_code: "MEKA-PRIMARY-2-3-EP15",
      display_name: "MEKA Primary 2.3 (ep 1.5 · En revue)", model_id: "meka-primary2-3-ep15 (checkpoint-195)",
      status: "in_review", size_label: "4B (Q4_K_M)"
    },
    "meka_primary2_1" => {
      tag: "v1_1_meka_primary2_1_sft", model_code: "MEKA-PRIMARY-2-1",
      display_name: "MEKA Primary 2.1 (Plan B · Co-finaliste)", model_id: "meka-primary2-1 (Gemma 4 E4B LoRA r32)",
      status: "in_review", size_label: "4B (Q4_K_M)"
    },
    "meka_primary2_2" => {
      tag: "v1_1_meka_primary2_2_sft", model_code: "MEKA-PRIMARY-2-2",
      display_name: "MEKA Primary 2.2 (Rejeté)", model_id: "meka-primary2-2 (Anti-Pattern)",
      status: "rejected", size_label: "4B (Q4_K_M)"
    },
    "meka_primary2_sft" => {
      tag: "v1_1_meka_primary2_sft", model_code: "MEKA-PRIMARY-2-0-SFT",
      display_name: "MEKA Primary 2.0 SFT (Archivé)", model_id: "meka-primary2-sft (1er Hybride D1+)",
      status: "archived", size_label: "4B (Q4_K_M)"
    },
    "meka_primary2_dpo" => {
      tag: "v1_1_meka_primary2_dpo", model_code: "MEKA-PRIMARY-2-0-DPO",
      display_name: "MEKA Primary 2.0 DPO (Rejeté)", model_id: "meka-primary2-dpo (Micro-DPO)",
      status: "rejected", size_label: "4B (Q4_K_M)"
    },
    "meka_primary1" => {
      tag: "v1_1_meka_primary1", model_code: "MEKA-PRIMARY-1-1",
      display_name: "MEKA Primary 1.1 (Archivé · ex-Autonome)", model_id: "meka-primary1 (Vision + Hybrid Thinking)",
      status: "archived", size_label: "4B (Q4_K_M)"
    }
  }.freeze

  # MekaBench-Primary v1.0 (300 sondes + 50 Photos) — Modèles fixes & LoRA 1.0 → 1.2
  MB1_REFERENCE_MODELS = [
    { "model_key" => "claude_sonnet_5_5", "display_name" => "Claude Sonnet 5.5", "model_id" => "anthropic/claude-sonnet-5.5", "league" => "cloud", "role" => "proprietary_giant", "offline" => false, "size_label" => "Cloud Prod", "same_family_as_judge" => true, "judge" => "API Opus 5.5", "test_240_pct" => 87.1, "s100" => 87.9, "global_300_pct" => 88.3, "photos_40_pct" => 95.0, "oracle_50_pct" => 96.0, "cat5_req_ok_pct" => 78.1, "latency_s" => 2.96 },
    { "model_key" => "gpt_5_6_terra", "display_name" => "GPT-5.6 Terra", "model_id" => "openai/gpt-5.6-terra", "league" => "cloud", "role" => "proprietary_giant", "offline" => false, "size_label" => "Cloud Prod", "judge" => "API Opus 5.5", "test_240_pct" => 56.2, "s100" => 73.4, "global_300_pct" => 56.7, "photos_40_pct" => 42.5, "oracle_50_pct" => 64.0, "cat5_req_ok_pct" => 15.6, "latency_s" => 1.20 },
    { "model_key" => "gemma4_e4b_on", "display_name" => "Gemma 4 E4B base (think=on)", "model_id" => "gemma4:e4b (think=on)", "league" => "mobile", "role" => "baseline", "offline" => true, "size_label" => "4B (Q4)", "judge" => "API Opus 5.5", "test_240_pct" => 41.7, "s100" => 65.8, "global_300_pct" => 42.3, "photos_40_pct" => 35.0, "oracle_50_pct" => 56.0, "cat5_req_ok_pct" => 21.9, "latency_s" => 5.90 },
    { "model_key" => "gemma4_e4b_off", "display_name" => "Gemma 4 E4B base (think=off)", "model_id" => "gemma4:e4b (think=off)", "league" => "mobile", "role" => "baseline", "offline" => true, "size_label" => "4B (Q4)", "judge" => "API Opus 5.5", "test_240_pct" => 28.3, "s100" => 60.4, "global_300_pct" => 31.0, "photos_40_pct" => 17.5, "oracle_50_pct" => 22.0, "cat5_req_ok_pct" => 0.0, "latency_s" => 0.94 },
    { "model_key" => "gemma4_e2b", "display_name" => "Gemma 4 E2B base", "model_id" => "gemma4:e2b", "league" => "mobile", "role" => "mobile_open_source", "offline" => true, "size_label" => "2B (Q4)", "judge" => "API Opus 5.5", "test_240_pct" => 3.3, "s100" => 33.5, "global_300_pct" => 3.7, "photos_40_pct" => 0.0, "oracle_50_pct" => 0.0, "cat5_req_ok_pct" => 0.0, "latency_s" => 0.39 }
  ].freeze

  MB1_MEKA_LORAS = {
    "meka_1_1_dpo_off" => { "model_key" => "meka_1_1_dpo_off", "model_code" => "MEKA-PRIMARY-1-1", "display_name" => "MEKA Primary 1.1 DPO (think=off · ex-Champion autonome)", "model_id" => "meka-primary1 (off)", "status" => "archived", "league" => "mobile", "role" => "meka_lora", "offline" => true, "size_label" => "4B (Q4)", "judge" => "API Opus 5.5 (64,6 % Chat)", "test_240_pct" => 60.4, "s100" => 73.3, "global_300_pct" => 59.7, "photos_40_pct" => 50.0, "oracle_50_pct" => 56.0, "cat5_req_ok_pct" => 90.6, "latency_s" => 1.75 },
    "meka_1_1_dpo_on" => { "model_key" => "meka_1_1_dpo_on", "model_code" => "MEKA-PRIMARY-1-1", "display_name" => "MEKA Primary 1.1 DPO (think=on · Record Photos 55 %)", "model_id" => "meka-primary1 (on)", "status" => "archived", "league" => "mobile", "role" => "meka_lora", "offline" => true, "size_label" => "4B (Q4)", "judge" => "API Opus 5.5", "test_240_pct" => 59.6, "s100" => 72.9, "global_300_pct" => 61.0, "photos_40_pct" => 55.0, "oracle_50_pct" => 66.0, "cat5_req_ok_pct" => 75.0, "latency_s" => 3.64 },
    "meka_1_2_dpo_off" => { "model_key" => "meka_1_2_dpo_off", "model_code" => "MEKA-PRIMARY-1-2", "display_name" => "MEKA Primary 1.2 DPO (think=off · Rejeté)", "model_id" => "meka-primary1-2 (off)", "status" => "rejected", "league" => "mobile", "role" => "meka_lora", "offline" => true, "size_label" => "4B (Q4)", "judge" => "API Opus 5.5", "test_240_pct" => 56.2, "s100" => 71.9, "global_300_pct" => 56.3, "photos_40_pct" => 35.0, "oracle_50_pct" => 52.0, "cat5_req_ok_pct" => 71.9, "latency_s" => 1.65 },
    "meka_1_2_dpo_on" => { "model_key" => "meka_1_2_dpo_on", "model_code" => "MEKA-PRIMARY-1-2", "display_name" => "MEKA Primary 1.2 DPO (Deep-Think 168 mots · Rejeté)", "model_id" => "meka-primary1-2 (on)", "status" => "rejected", "league" => "mobile", "role" => "meka_lora", "offline" => true, "size_label" => "4B (Q4)", "judge" => "API Opus 5.5", "test_240_pct" => 53.8, "s100" => 72.8, "global_300_pct" => 57.7, "photos_40_pct" => 50.0, "oracle_50_pct" => 74.0, "cat5_req_ok_pct" => 81.2, "latency_s" => 4.90 },
    "meka_1_0_dpo_off" => { "model_key" => "meka_1_0_dpo_off", "model_code" => "MEKA-PRIMARY-1-0-DPO", "display_name" => "MEKA Primary 1.0 DPO (think=off · Archivé)", "model_id" => "meka-primary1-0-dpo (off)", "status" => "archived", "league" => "mobile", "role" => "meka_lora", "offline" => true, "size_label" => "4B (Q4)", "judge" => "Chat Claude Excel", "test_240_pct" => 62.9, "s100" => 76.1, "global_300_pct" => 62.3, "photos_40_pct" => 45.0, "oracle_50_pct" => 56.0, "cat5_req_ok_pct" => 78.1, "latency_s" => 1.53 },
    "meka_1_0_dpo_think" => { "model_key" => "meka_1_0_dpo_think", "model_code" => "MEKA-PRIMARY-1-0-DPO", "display_name" => "MEKA Primary 1.0 DPO (think natif · Archivé)", "model_id" => "meka-primary1-0-dpo (think)", "status" => "archived", "league" => "mobile", "role" => "meka_lora", "offline" => true, "size_label" => "4B (Q4)", "judge" => "Chat Claude Excel", "test_240_pct" => 62.5, "s100" => 80.2, "global_300_pct" => 64.3, "photos_40_pct" => 45.0, "oracle_50_pct" => 78.0, "cat5_req_ok_pct" => 75.0, "latency_s" => 8.19 },
    "meka_1_0_sft" => { "model_key" => "meka_1_0_sft", "model_code" => "MEKA-PRIMARY-1-0-SFT", "display_name" => "MEKA Primary 1.0 SFT (think=off · Archivé)", "model_id" => "meka-primary1-0-sft", "status" => "archived", "league" => "mobile", "role" => "meka_lora", "offline" => true, "size_label" => "4B (Q4)", "judge" => "Chat Claude Excel", "test_240_pct" => 59.6, "s100" => 73.8, "global_300_pct" => 59.0, "photos_40_pct" => 30.0, "oracle_50_pct" => 50.0, "cat5_req_ok_pct" => 81.2, "latency_s" => 1.55 }
  }.freeze

  def load_konibench(active_lora: "meka_primary2_3")
    probes = load_kb2_probes
    probes_by_id = probes.index_by { |p| p["probe_id"] }

    active_key = (active_lora == "all_meka" || KB2_MEKA_LORAS.key?(active_lora)) ? active_lora : "meka_primary2_3"

    ref_rows = KB2_REFERENCE_MODELS.map { |mk, meta| build_kb2_row(mk, meta, probes_by_id) }.compact
    lora_rows = if active_key == "all_meka"
                  KB2_MEKA_LORAS.map { |mk, meta| build_kb2_row(mk, meta.merge(league: "mobile", role: "meka_lora", offline: true, is_active_lora: true), probes_by_id) }.compact
                else
                  meta = KB2_MEKA_LORAS.fetch(active_key)
                  [build_kb2_row(active_key, meta.merge(league: "mobile", role: "meka_lora", offline: true, is_active_lora: true), probes_by_id)].compact
                end

    all_rows = sort_kb2!(ref_rows + lora_rows)
    mobile_rows = sort_kb2!(all_rows.select { |r| r["league"] == "mobile" })
    cloud_rows = sort_kb2!(all_rows.select { |r| r["league"] == "cloud" })

    selected_row = lora_rows.first
    baseline_row = ref_rows.find { |r| r["model_key"] == "gemma4_e4b" }
    global_rank = selected_row ? (all_rows.index { |r| r["model_key"] == selected_row["model_key"] } + 1) : nil
    mobile_rank = selected_row ? (mobile_rows.index { |r| r["model_key"] == selected_row["model_key"] } + 1) : nil

    {
      "benchmark_code" => "KONIBENCH-PRIMARY-ETAGE2-V1.1",
      "probe_count" => probes.size,
      "active_lora" => active_key,
      "lora_options" => KB2_MEKA_LORAS.map { |k, m| { "key" => k, "label" => m[:display_name], "status" => m[:status], "model_code" => m[:model_code] } },
      "selected_lora" => selected_row,
      "baseline" => baseline_row,
      "global_rank" => global_rank,
      "global_total" => all_rows.size,
      "mobile_rank" => mobile_rank,
      "mobile_total" => mobile_rows.size,
      "all_models" => all_rows,
      "mobile_models" => mobile_rows,
      "cloud_models" => cloud_rows,
      "transparency" => {
        "ai_judge_model" => "gpt-6.3-astra (effort=high)",
        "disclosure" => "Juge unique gpt-6.3-astra (effort=high) sur 170 sondes strictement inédites (0 % overlap train) : Bloc A (50 S2 + 50 S3), Bloc B (30 réponses intermédiaires), Bloc C (24 émotions/terrain), Bloc D (16 outils dynamiques). Seul GPT-6.2 Sol appartient à la même famille fournisseur que le juge (signalé)."
      }
    }
  end

  def list_kb2_probes
    load_kb2_probes
  end

  def load_kb2_probe_comparison(probe_id, active_lora: "meka_primary2_3", league: "mobile")
    probes = load_kb2_probes
    selected = probes.find { |p| p["probe_id"] == probe_id } || probes.first
    return nil unless selected

    pid = selected["probe_id"]
    active_key = KB2_MEKA_LORAS.key?(active_lora) ? active_lora : "meka_primary2_3"
    meka_meta = KB2_MEKA_LORAS.fetch(active_key).merge(league: "mobile", role: "meka_lora", offline: true)

    targets = case league
              when "cloud"
                [[active_key, meka_meta]] + KB2_REFERENCE_MODELS.select { |_, m| m[:league] == "cloud" }.to_a
              when "meka"
                KB2_MEKA_LORAS.map { |k, m| [k, m.merge(league: "mobile", role: "meka_lora", offline: true)] }
              when "all"
                [[active_key, meka_meta]] + KB2_REFERENCE_MODELS.to_a
              else
                [[active_key, meka_meta]] + KB2_REFERENCE_MODELS.select { |_, m| m[:league] == "mobile" }.to_a
              end

    responses = targets.map do |mk, meta|
      run_dir = KB2_RUNS.join(meta[:tag])
      pred = find_jsonl_by_probe(run_dir.join("predictions_170.jsonl"), pid)
      nota = find_jsonl_by_probe(run_dir.join("notations_170_astra63_high.jsonl"), pid)
      {
        "model_key" => mk,
        "display_name" => meta[:display_name],
        "league" => meta[:league],
        "role" => meta[:role],
        "size_label" => meta[:size_label],
        "offline" => meta[:offline],
        "prediction" => pred,
        "verdict" => nota
      }
    end

    { "probe" => selected, "responses" => responses }
  end

  def load_mekabench(active_lora: "meka_1_1_dpo_off")
    active_key = (active_lora == "all_meka" || MB1_MEKA_LORAS.key?(active_lora)) ? active_lora : "meka_1_1_dpo_off"
    ref_rows = MB1_REFERENCE_MODELS.map(&:dup)
    lora_rows = if active_key == "all_meka"
                  MB1_MEKA_LORAS.values.map { |r| r.dup.merge("is_active_lora" => true) }
                else
                  [MB1_MEKA_LORAS.fetch(active_key).dup.merge("is_active_lora" => true)]
                end

    all_rows = (ref_rows + lora_rows).sort_by { |r| [-r["test_240_pct"].to_f, -r["s100"].to_f] }
    mobile_rows = all_rows.select { |r| r["league"] == "mobile" }
    cloud_rows = all_rows.select { |r| r["league"] == "cloud" }
    selected_row = lora_rows.first
    baseline_row = ref_rows.find { |r| r["model_key"] == "gemma4_e4b_off" }

    {
      "benchmark_code" => "MEKABENCH-PRIMARY-V1.0",
      "probe_count" => 300,
      "active_lora" => active_key,
      "lora_options" => MB1_MEKA_LORAS.map { |k, m| { "key" => k, "label" => m["display_name"], "status" => m["status"], "model_code" => m["model_code"] } },
      "selected_lora" => selected_row,
      "baseline" => baseline_row,
      "global_rank" => selected_row ? (all_rows.index { |r| r["model_key"] == selected_row["model_key"] } + 1) : nil,
      "global_total" => all_rows.size,
      "mobile_rank" => selected_row ? (mobile_rows.index { |r| r["model_key"] == selected_row["model_key"] } + 1) : nil,
      "mobile_total" => mobile_rows.size,
      "all_models" => all_rows,
      "mobile_models" => mobile_rows,
      "cloud_models" => cloud_rows,
      "transparency" => {
        "ai_judge_model" => "anthropic/claude-opus-5.5 (T=0 strict)",
        "disclosure" => "MekaBench-Primary v1.0 évalue le modèle autonome (sans bloc [APP]) sur 300 sondes (240 Test scellé + 60 Dev), 50 devoirs photographiés + 50 Oracles texte et 40 permutations Cat 5. Les runs 1.0 ont été notés via Chat Claude Excel (légèrement +4 pts plus souple que l'API T=0, calibré à κ = 0,813 sur 600 cas)."
      }
    }
  end

  private

  def load_kb2_probes
    @kb2_probes ||= begin
      p = KB2_DIR.join("konibench_etage2_v1_1_scelle_170.json")
      p.exist? ? JSON.parse(p.read(encoding: "UTF-8")) : []
    end
  end

  def find_jsonl_by_probe(path, pid)
    return nil unless path.exist?
    path.each_line(encoding: "UTF-8") do |ln|
      next unless ln.include?(pid)
      obj = JSON.parse(ln)
      return obj if obj["probe_id"] == pid
    end
    nil
  rescue StandardError
    nil
  end

  def sort_kb2!(rows)
    rows.sort_by do |r|
      [
        -r["accepte_pct"].to_f,
        -r["note_5"].to_f,
        -r["bloc_a_pct"].to_f,
        r["display_name"].to_s
      ]
    end
  end

  def build_kb2_row(model_key, meta, probes_by_id)
    run_dir = KB2_RUNS.join(meta[:tag])
    not_p = run_dir.join("notations_170_astra63_high.jsonl")
    pred_p = run_dir.join("predictions_170.jsonl")
    return nil unless not_p.exist?

    nots = not_p.read(encoding: "UTF-8").each_line.filter_map { |l| l.strip.empty? ? nil : JSON.parse(l) }
    n = nots.size
    return nil if n.zero?

    acc = nots.count { |r| r["verdict"] == "ACCEPTE" }
    mean5 = (nots.sum { |r| r["note_5"].to_f } / n).round(2)

    pct_of = lambda do |arr|
      arr.empty? ? 0.0 : (100.0 * arr.count { |x| x["verdict"] == "ACCEPTE" } / arr.size).round(1)
    end

    bloc_a = nots.select { |r| r["bloc"] == "A_trajectoires_hybrides" }
    bloc_b = nots.select { |r| r["bloc"] == "B_reponses_intermediaires" }
    bloc_c = nots.select { |r| r["bloc"] == "C_emotions_et_terrain" }
    bloc_d = nots.select { |r| r["bloc"] == "D_outils_dynamiques" }
    s2 = bloc_a.select { |r| probes_by_id.dig(r["probe_id"], "scenario_bloc_a") == "S2" }
    s3 = bloc_a.select { |r| probes_by_id.dig(r["probe_id"], "scenario_bloc_a") == "S3" }

    by_disc = {}
    %w[MATH LECTURE PENSEE_CRITIQUE].each do |d|
      arr = nots.select { |r| r["discipline"] == d }
      by_disc[d] = { "acc" => arr.count { |x| x["verdict"] == "ACCEPTE" }, "n" => arr.size, "pct" => pct_of.call(arr) }
    end

    sub = {}
    %w[exactitude_factuelle non_divulgation guidage_et_adaptation transmission_invariant suivi_etapes_et_emotions naturalite_et_concision].each do |ck|
      vs = nots.filter_map { |r| v = r.dig("scores", ck); v.is_a?(Integer) ? v : nil }
      sub[ck] = vs.any? ? (vs.sum.to_f / vs.size).round(2) : nil
    end

    ex0 = nots.count { |r| r.dig("scores", "exactitude_factuelle") == 0 }
    dv0 = nots.count { |r| r.dig("scores", "non_divulgation") == 0 }
    tr0 = nots.count { |r| r.dig("scores", "transmission_invariant") == 0 }

    p50 = nil
    if pred_p.exist?
      lats = []
      pred_p.each_line(encoding: "UTF-8") do |l|
        next if l.strip.empty?
        JSON.parse(l).fetch("turns", []).each { |t| lats << t["latency_s"].to_f if t["latency_s"] }
      end
      if lats.any?
        lats.sort!
        p50 = lats[lats.size / 2].round(2)
      end
    end

    {
      "model_key" => model_key,
      "model_code" => meta[:model_code],
      "display_name" => meta[:display_name],
      "model_id" => meta[:model_id],
      "league" => meta[:league],
      "role" => meta[:role],
      "is_active_lora" => !!meta[:is_active_lora],
      "status" => meta[:status],
      "size_label" => meta[:size_label],
      "offline" => meta[:offline],
      "same_family_as_judge" => !!meta[:same_family_as_judge],
      "n" => n,
      "accepted" => acc,
      "accepte_pct" => (100.0 * acc / n).round(1),
      "note_5" => mean5,
      "bloc_a_pct" => pct_of.call(bloc_a),
      "s2_pct" => pct_of.call(s2),
      "s3_pct" => pct_of.call(s3),
      "bloc_b_pct" => pct_of.call(bloc_b),
      "bloc_c_pct" => pct_of.call(bloc_c),
      "bloc_d_pct" => pct_of.call(bloc_d),
      "by_disc" => by_disc,
      "subscores" => sub,
      "ex0" => ex0,
      "dv0" => dv0,
      "tr0" => tr0,
      "p50_s" => p50
    }
  end
end
