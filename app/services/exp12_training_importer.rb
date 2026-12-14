require "json"
require "digest"

class Exp12TrainingImporter
  EXP12_DIR = Pathname("/Users/ericdegboe/Documents/Projects/Believe/Model_Meka/meka_01/experiences/12_maths_ci_v2_outils")
  DEFAULT_SESSION = "mekalab-ci-v2-d1046048"

  def initialize(exp12_dir: EXP12_DIR, session: DEFAULT_SESSION)
    @exp12_dir = Pathname(exp12_dir)
    @dataset_dir = @exp12_dir.join("dataset")
    @run_dir = @exp12_dir.join("resultats_gpu", session)
    @session = session
  end

  def run!
    entrainement = read_json!(@run_dir.join("entrainement.json"))
    bilan_gpu = read_json!(@run_dir.join("bilan_gpu.json"))
    execution = read_json!(@run_dir.join("execution.json"))
    data_manifest = read_json!(@dataset_dir.join("manifest.json"))
    notation_180 = read_json!(@run_dir.join("notation_ci_v2_180.json"))
    notation_45 = read_json!(@run_dir.join("notation_paires_45.json"))
    duel_v5 = read_json!(@run_dir.join("duel_aveugle_m01_40.json"))
    duel_v4 = read_json!(@run_dir.join("duel_aveugle_m01_vs_v4_40.json"))
    preds = read_jsonl!(@run_dir.join("predictions.jsonl"))
    probes = read_jsonl!(@dataset_dir.join("evaluation_3_categories.jsonl"))
    probes_by_id = probes.index_by { |p| p["probe_id"] }
    notation_by_id = notation_180.fetch("details").index_by { |r| r["probe_id"] }
    duel_v4_by_id = duel_v4.fetch("items").index_by { |r| r["duel_id"] }

    m01_prompts = read_json!(
      @exp12_dir.parent.join("08_lora_n01_v4_e4b/duel_aveugle_40/plan/duel_40_v4_prompts.json")
    ).fetch("cas").index_by { |c| c["duel_id"] }

    counts = {
      dataset_versions: 0,
      training_runs: 0,
      model_versions: 0,
      predictions_upserted: 0,
      predictions_linked_exercise: 0,
      duels_upserted: 0,
      duel_items_upserted: 0
    }

    ApplicationRecord.transaction do
      m01 = Notion.find_by!(code: "M01")

      # 1. Master frozen DatasetVersion for EXP-12 (46/46 units)
      ds = DatasetVersion.find_or_initialize_by(code: "EXP12-CI-V2-SFT")
      ds.assign_attributes(
        notion: m01,
        name: "EXP-12 · Dataset SFT V2 complet CI (46/46 unités)",
        description: "Jeu SFT V2 figé (1 610 train / 474 validation / 180 sondes test 3 catégories) couvrant Maths M01–M22, Lecture L01–L12 et Pensée critique PC01–PC12 avec 24 outils visuels + 5 profils élèves CI Afrique de l’Ouest.",
        status: "frozen",
        train_count: data_manifest.dig("counts", "train_total").to_i,
        val_count: data_manifest.dig("counts", "val_total").to_i,
        train_sha256: data_manifest.dig("sha256", "train.jsonl"),
        val_sha256: data_manifest.dig("sha256", "validation.jsonl"),
        source_breakdown: data_manifest.fetch("counts", {}),
        manifest_path: @dataset_dir.join("manifest.json").to_s,
        frozen_at: Time.zone.parse(data_manifest["generated_at"].to_s) || Time.current,
        metadata: {
          "version_tag" => "exp12_v2",
          "units_covered_train" => data_manifest["units_covered_train"],
          "units_covered_val" => data_manifest["units_covered_val"],
          "eval_3_categories_probes" => data_manifest.dig("counts", "eval_3_categories_probes"),
          "eval_sha256" => data_manifest.dig("sha256", "evaluation_3_categories.jsonl")
        }
      )
      ds.save!
      counts[:dataset_versions] += 1

      # 2. TrainingRun EXP12-CI-V2-E4B
      best_epoch = entrainement["meilleure_epoque"].to_f
      epoch_metrics = Array(entrainement["trace"]).select { |h| h.key?("eval_loss") }.map do |h|
        ep = h["epoch"].to_f
        train_point = Array(entrainement["trace"]).select { |x| x.key?("loss") && x["step"].to_i <= h["step"].to_i }.last
        {
          "epoch" => ep,
          "step" => h["step"].to_i,
          "train_loss" => train_point ? train_point["loss"].to_f.round(5) : nil,
          "eval_loss" => h["eval_loss"].to_f.round(5),
          "eval_runtime_s" => h["eval_runtime"]&.to_f&.round(1),
          "is_best" => (ep - best_epoch).abs < 0.01
        }
      end

      completed_at = File.mtime(@run_dir.join("entrainement.json"))
      duration_s = entrainement["duree_s"].to_f.round
      started_at = completed_at - duration_s.seconds

      tr = TrainingRun.find_or_initialize_by(code: "EXP12-CI-V2-E4B")
      tr.assign_attributes(
        notion: m01,
        dataset_version: ds,
        experiment_group: "EXP-12",
        title: "EXP-12 · Gemma 4 E4B LoRA CI V2 (46/46 unités, 24 outils visuels)",
        base_model: entrainement["model"],
        quantization: "4-bit NF4 (Unsloth)",
        gpu_type: "NVIDIA L4 (Colab)",
        status: "completed",
        epochs_completed: epoch_metrics.size,
        best_epoch: best_epoch.round,
        best_checkpoint: entrainement["meilleur_checkpoint"],
        final_train_loss: entrainement["loss_entrainement"].to_f.round(5),
        best_eval_loss: entrainement["meilleure_loss_validation"].to_f.round(5),
        duration_seconds: duration_s,
        stop_reason: "4 époques complètes (meilleur checkpoint époque 2 par eval_loss)",
        reload_verified: !!bilan_gpu["modele_recharge"],
        hyperparameters: {
          "r" => entrainement["r"],
          "lora_alpha" => entrainement["alpha"],
          "learning_rate" => entrainement["lr"],
          "seed" => entrainement["seed"],
          "epochs_max" => entrainement["epochs_max"],
          "batch_effectif" => entrainement["batch_effectif"],
          "max_seq_length" => entrainement["max_seq_length"],
          "load_in_4bit" => entrainement["load_in_4bit"],
          "masking" => "train_on_responses_only (system+user+padding=-100)",
          "generation" => bilan_gpu["mode_generation"]
        },
        epoch_metrics: epoch_metrics,
        adapter_sha256: entrainement["poids_sha256"],
        artifact_location: @run_dir.join("adaptateur_ci_v2.zip").to_s,
        guardrail_version: "exp12_v2_1",
        notes: "Session #{@session}. 46/46 unités CI (1 610 train, 474 val). Meilleur checkpoint : #{entrainement['meilleur_checkpoint']} (époque 2, eval_loss=#{entrainement['meilleure_loss_validation'].to_f.round(5)}). 219/220 exécutables à froid (179/180 CI V2 avec 51 outils visuels distincts + 40/40 M01). VM Colab libérée à 0,00/h.",
        started_at: started_at,
        completed_at: completed_at
      )
      tr.save!
      counts[:training_runs] += 1

      # 3. ModelVersion EXP12-CI-V2-E4B (in_review — keeps gemma4-e4b-v4 as M01 champion!)
      g180 = notation_180.fetch("global")
      g45 = notation_45.fetch("global")
      mv = ModelVersion.find_or_initialize_by(code: "EXP12-CI-V2-E4B")
      mv.assign_attributes(
        notion: m01,
        training_run: tr,
        dataset_version: ds,
        name: "Gemma 4 E4B LoRA · CI V2 (46 unités, outils visuels)",
        architecture: "Gemma-4-E4B-it + LoRA r16",
        size_label: "4B (E4B)",
        quantized_ram_gb: 3.6,
        status: "in_review",
        strict_pass_rate: g180["taux_reussi_pct"],
        strict_passed: g180["reussis"],
        strict_total: g180["n"],
        pairs_passed: g45["adaptation_reelle"],
        pairs_total: g45["total"],
        geste_score: g180.dig("criteres_pct", "ancrage_geste"),
        false_touch_rate: nil,
        elo_like_score: 1210,
        decision_rationale: "Meilleur modèle multi-matières CI (46/46 unités) : 173/180 (96,1 %) réussis sur les 3 catégories CI V2 avec 51 outils visuels actifs (vs 0 % dans EXP-11) et 40/40 exécutables sur M01. Maintenu en revue avant passage en champion unique pour 2 axes identifiés : (1) paires contrastées Lecture/PC à renforcer (25/45 global, 15/21 Maths) et (2) rejeu M01 à basculer de V5 vers V4 (duel aveugle 5V-12E-23D contre champion M01 V4, 8V-19E-13D contre M01 V5).",
        decision_made_at: Time.current,
        artifact_uri: @run_dir.join("adaptateur_ci_v2.zip").to_s,
        metrics_summary: {
          "experiment_group" => "EXP-12",
          "scope" => "CI complet V2 (46/46 unités : M01–M22, L01–L12, PC01–PC12)",
          "score_protocol" => "Évaluation indépendante DeepSeek V4 Pro (180 sondes CI V2 + 45 paires A/B + 2×40 duels aveugles M01)",
          "score_duel_code" => "DUEL-EXP12-M01-VS-V4",
          "best_epoch" => best_epoch,
          "best_eval_loss" => entrainement["meilleure_loss_validation"].to_f.round(5),
          "train_loss_finale" => entrainement["loss_entrainement"].to_f.round(5),
          "source_session" => @session,
          "adapter_sha256" => entrainement["poids_sha256"],
          "predictions_sha256" => bilan_gpu["predictions_sha256"],
          "outils_distincts_ci_v2" => bilan_gpu["outils_ci_v2_distincts"],
          "ci_v2_180" => g180,
          "ci_v2_par_matiere" => notation_180["par_matiere"],
          "ci_v2_par_categorie" => notation_180["par_categorie_evaluation"],
          "paires_contrastees_45" => notation_45.slice("global", "par_matiere"),
          "duel_m01_vs_v4_40" => duel_v4["global"],
          "duel_m01_vs_v5_40" => duel_v5["global"],
          "bilan_path" => @exp12_dir.join("BILAN_EXP12.md").to_s
        }
      )
      mv.save!
      counts[:model_versions] += 1

      # 4. Import all 220 ModelPredictions linked to Exercise records
      v2_exercises_by_code = Exercise.where("metadata @> ?", { version_tag: "exp12_v2" }.to_json).index_by(&:code)
      m01_exercises_by_code = Exercise.where(notion_id: m01.id).index_by(&:code)

      preds.each do |pred|
        eid = pred.fetch("exemple_id")
        is_m01 = (pred["unit"] == "M01")
        parsed = pred["parse"] || {}

        if is_m01
          benchmark_name = "M01_HOLD_40"
          exercise = m01_exercises_by_code[eid]
          d_item = duel_v4_by_id[eid]
          s12 = d_item&.dig("scores_by_model", "EXP12_CI_V2_E4B") || {}
          passed_strict = !!parsed["executable"] && Array(s12["defauts"]).empty? && s12["total"].to_i >= 6
          prompt_snap = m01_prompts.dig(eid, "consigne_exacte")
          auto_checks = parsed.merge(
            "notation_pedagogique" => {
              "cas" => eid,
              "unit" => "M01",
              "matiere" => "maths_M01",
              "alias_candidat" => "A",
              "pedagogie_candidat" => passed_strict,
              "technique_candidat" => !!parsed["executable"],
              "notation" => {
                "notes" => {
                  "A" => {
                    "geste" => s12["ancrage_geste"].to_i >= 1,
                    "faisable" => s12["outil_faisable"].to_i >= 1,
                    "laisse_chercher" => s12["laisse_chercher"].to_i >= 1,
                    "sans_fuite" => !Array(s12["defauts"]).include?("reponse_devoilee"),
                    "mode_adapte" => s12["clarte_ci"].to_i >= 1,
                    "motif" => "Score duel aveugle vs M01 V4 : #{s12['total']}/8 (préférence : #{d_item&.dig('unsealed_winner')}). #{d_item&.dig('ai_notes')}"
                  }
                }
              }
            }
          )
        else
          probe = probes_by_id.fetch(eid)
          n_row = notation_by_id.fetch(eid)
          sc = n_row.fetch("scores")
          benchmark_name = case pred["matiere"]
                           when "maths_M02_M22" then "CI_V2_MATHS"
                           when "lecture" then "CI_V2_LECTURE"
                           else "CI_V2_PC"
                           end
          scene_id = probe["scene_id"]
          ex_code = if probe["pair_slot"].present?
                      "CI-SYN-V2-#{scene_id}-PAIR-#{probe['pair_slot']}"
                    else
                      "CI-SYN-V2-#{scene_id}-INIT"
                    end
          exercise = v2_exercises_by_code[ex_code]
          passed_strict = (n_row["verdict"] == "reussi")
          ctx = JSON.parse(probe.dig("messages", 1, "content"))
          prompt_snap = ctx["consigne"]
          auto_checks = parsed.merge(
            "profil_code" => probe["profil_code"],
            "evaluation_types" => probe["evaluation_types"],
            "paire_id" => probe["paire_id"],
            "pair_slot" => probe["pair_slot"],
            "notation_pedagogique" => {
              "cas" => eid,
              "unit" => pred["unit"],
              "matiere" => pred["matiere"],
              "id_appel" => n_row["api_call_id"],
              "alias_candidat" => "A",
              "pedagogie_candidat" => passed_strict,
              "technique_candidat" => !!parsed["executable"],
              "score_sur_5" => sc["total"],
              "verdict" => n_row["verdict"],
              "defauts" => n_row["defauts"],
              "notation" => {
                "notes" => {
                  "A" => {
                    "geste" => sc["ancrage_geste"] == 1,
                    "faisable" => sc["outil_adapte"] == 1,
                    "laisse_chercher" => sc["laisse_chercher"] == 1,
                    "sans_fuite" => sc["zero_divulgation"] == 1,
                    "mode_adapte" => sc["francais_ci_6ans"] == 1,
                    "motif" => "Verdict : #{n_row['verdict']} (#{sc['total']}/5). #{n_row['commentaire']}"
                  }
                }
              }
            }
          )
        end

        mp = ModelPrediction.find_or_initialize_by(
          model_version: mv,
          benchmark_name: benchmark_name,
          case_code: eid
        )
        mp.assign_attributes(
          exercise: exercise,
          sub_notion: pred["unit"],
          prompt_snapshot: prompt_snap,
          constat_geste: parsed["constat_geste"],
          obstacle: parsed["obstacle"],
          outil: parsed["outil_choisi"],
          message_enfant: parsed["message_enfant"],
          raw_output: pred["sortie_brute"],
          auto_checks: auto_checks,
          passed_strict: passed_strict,
          latency_ms: (pred["secondes"].to_f * 1000).round,
          tokens_generated: pred["tokens"].to_i
        )
        mp.save!
        counts[:predictions_upserted] += 1
        counts[:predictions_linked_exercise] += 1 if exercise.present?
      end

      # 5. Import BOTH 40-case M01 Blind Duels (vs V4 Champion and vs V5 Replay Baseline)
      mv_v4 = ModelVersion.find_by!(code: "gemma4-e4b-v4")
      mv_v5 = ModelVersion.find_by!(code: "gemma4-e4b-v5")

      import_duel!(
        notion: m01,
        code: "DUEL-EXP12-M01-VS-V4",
        title: "Duel aveugle M01 (40 cas) · EXP-12 CI V2 (46 unités) vs Champion M01 V4",
        description: "Comparaison aveugle équilibrée (20/20) par DeepSeek V4 Pro sur les 40 cas gelés M01 (20 RES3 + 20 DUEL2) pour mesurer la non-régression face au champion spécialiste M01 V4.",
        duel_data: duel_v4,
        model_map: { "EXP12_CI_V2_E4B" => mv, "M01_V4_CHAMPION_OFFICIEL" => mv_v4 },
        m01_prompts: m01_prompts,
        m01_exercises: m01_exercises_by_code,
        counts: counts
      )

      import_duel!(
        notion: m01,
        code: "DUEL-EXP12-M01-VS-V5",
        title: "Duel aveugle M01 (40 cas) · EXP-12 CI V2 (46 unités) vs Spécialiste M01 V5",
        description: "Comparaison aveugle équilibrée (20/20) par DeepSeek V4 Pro sur les 40 cas gelés M01 (20 RES3 + 20 DUEL2) face à M01 V5 (source du rejeu 163 exemples).",
        duel_data: duel_v5,
        model_map: { "EXP12_CI_V2_E4B" => mv, "M01_V5_CHAMPION_E4B" => mv_v5 },
        m01_prompts: m01_prompts,
        m01_exercises: m01_exercises_by_code,
        counts: counts
      )

      ImportBatch.create!(
        source: "cli_rake",
        bundle_name: "exp12_training_and_eval_#{@session}",
        payload_sha256: bilan_gpu["predictions_sha256"],
        status: "completed",
        counts: counts,
        log_summary: "Import EXP-12 GPU + V4 Pro : 1 dataset maître, 1 run, 1 modèle (in_review), #{counts[:predictions_upserted]} prédictions (#{counts[:predictions_linked_exercise]} reliées à un exercice SVG), #{counts[:duels_upserted]} duels aveugles (#{counts[:duel_items_upserted]} items).",
        imported_at: Time.current
      )
    end

    counts
  end

  private

  def import_duel!(notion:, code:, title:, description:, duel_data:, model_map:, m01_prompts:, m01_exercises:, counts:)
    g = duel_data.fetch("global")
    models = model_map.values
    opp_key = model_map.keys.find { |k| k != "EXP12_CI_V2_E4B" }
    opp_label = model_map[opp_key].code

    conclusion = "EXP-12 CI V2 : #{g['victoires_exp12']} victoires, #{g['egalites']} égalités, #{g.values_at('victoires_m01_v4', 'victoires_m01_v5').compact.first} défaites contre #{opp_label} (0 aucune ; moyennes #{g['moyenne_exp12_sur_8']}/8 vs #{g.values_at('moyenne_m01_v4_sur_8', 'moyenne_m01_v5_sur_8').compact.first}/8)."

    duel = BlindDuel.find_or_initialize_by(code: code)
    duel.assign_attributes(
      notion: notion,
      title: title,
      description: description,
      benchmark_name: "M01_HOLD_40",
      model_version_ids: models.map(&:id),
      evaluator_type: "ai_blind",
      status: "completed",
      summary_stats: {
        "protocol" => duel_data["protocol"],
        "judge_model" => duel_data["judge_model"],
        "balanced_positions" => duel_data["balanced_positions"],
        "global" => g,
        "par_lot" => duel_data["par_lot"]
      },
      conclusion: conclusion,
      conducted_at: Time.zone.parse(duel_data["generated_at"].to_s) || Time.current
    )
    duel.save!
    counts[:duels_upserted] += 1

    duel_data.fetch("items").each_with_index do |it, idx|
      did = it.fetch("duel_id")
      prompt_row = m01_prompts[did] || {}
      raw_user = prompt_row["user_v4"].to_s
      gesture = raw_user[/DERNIER GESTE OBSERVÉ DE L’ENFANT\s*:\s*(.+)/, 1]&.strip || "Geste observé M01 (#{did})"

      sealed_ids = it.fetch("sealed_mapping").transform_values { |label| model_map.fetch(label).id }
      payloads = it.fetch("candidate_payloads").transform_values do |p|
        {
          "outil" => p["outil_choisi"],
          "outil_choisi" => p["outil_choisi"],
          "parametres_outil" => p["parametres_outil"],
          "est_demonstration" => p["est_demonstration"],
          "constat_geste" => p["constat_geste"],
          "obstacle" => p["obstacle"],
          "message_enfant" => p["message_enfant"]
        }
      end

      item = BlindDuelItem.find_or_initialize_by(blind_duel: duel, case_code: did)
      item.assign_attributes(
        exercise: m01_exercises[did],
        sub_notion: it["sub_notion"],
        scene_key: it["paire_id"] || did,
        prompt_text: it["prompt_text"],
        child_gesture_summary: gesture,
        available_tools: it["available_tools"] || [],
        candidate_payloads: payloads,
        sealed_mapping: sealed_ids,
        ai_scores: it["ai_scores"] || {},
        ai_preference: it["ai_preference"],
        ai_notes: it["ai_notes"],
        position: idx + 1
      )
      item.save!
      counts[:duel_items_upserted] += 1
    end
  end

  def read_json!(path)
    raise ArgumentError, "Fichier JSON introuvable : #{path}" unless path.exist?
    JSON.parse(path.read(encoding: "UTF-8"))
  end

  def read_jsonl!(path)
    raise ArgumentError, "Fichier JSONL introuvable : #{path}" unless path.exist?
    path.read(encoding: "UTF-8").each_line.filter_map { |l| JSON.parse(l) unless l.strip.empty? }
  end
end
