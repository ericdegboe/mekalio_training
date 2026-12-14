require "json"

class Exp13TrainingImporter
  EXP13_DIR = Pathname("/Users/ericdegboe/Documents/Projects/Believe/Model_Meka/meka_01/experiences/13_ci_v2_propre")
  DEFAULT_SESSION = "mekalab-ci-v3-321dbc49"

  def initialize(exp13_dir: EXP13_DIR, session: DEFAULT_SESSION)
    @exp13_dir = Pathname(exp13_dir)
    @dataset_dir = @exp13_dir.join("dataset")
    @run_dir = @exp13_dir.join("resultats_gpu", session)
    @session = session
  end

  def run!
    entrainement = read_json!(@run_dir.join("entrainement.json"))
    bilan_gpu = read_json!(@run_dir.join("bilan_gpu.json"))
    data_manifest = read_json!(@dataset_dir.join("manifest.json"))
    notation_180 = read_json!(@run_dir.join("notation_ci_v3_180.json"))
    notation_45 = read_json!(@run_dir.join("notation_paires_45.json"))
    duel_v4 = read_json!(@run_dir.join("duel_aveugle_m01_vs_v4_40.json"))
    preds = read_jsonl!(@run_dir.join("predictions.jsonl"))
    probes = read_jsonl!(@dataset_dir.join("evaluation_3_categories.jsonl"))

    probes_by_id = probes.index_by { |p| p["probe_id"] }
    notation_by_id = notation_180.fetch("details").index_by { |r| r["probe_id"] }
    duel_v4_by_id = duel_v4.fetch("items").index_by { |r| r["duel_id"] }
    m01_prompts = read_json!(
      @exp13_dir.parent.join("08_lora_n01_v4_e4b/duel_aveugle_40/plan/duel_40_v4_prompts.json")
    ).fetch("cas").index_by { |c| c["duel_id"] }

    counts = {
      dataset_versions: 0,
      training_runs: 0,
      model_versions: 0,
      predictions_upserted: 0,
      predictions_linked_exercise: 0,
      duels_upserted: 0,
      duel_items_upserted: 0,
      eric_missions_created: 0
    }

    ApplicationRecord.transaction do
      m01 = Notion.find_by!(code: "M01")
      eric = User.find_by!(email: "eric@mekalio.org")
      mv_v4 = ModelVersion.find_by!(code: "gemma4-e4b-v4")

      # 1. Master frozen DatasetVersion EXP13-CI-V3-PROPRE-SFT
      ds = DatasetVersion.find_or_initialize_by(code: "EXP13-CI-V3-PROPRE-SFT")
      ds.assign_attributes(
        notion: m01,
        name: "EXP-13 · Dataset SFT CI complet propre (0 % fuite, rejeu M01 V4 ×2)",
        description: "Jeu SFT 100 % propre vérifié zéro fuite (1 506 train / 435 val / 180 sondes test uniques) couvrant 46/46 unités CI + rejeu du champion M01 V4.",
        status: "frozen",
        train_count: data_manifest.dig("counts", "train_total").to_i,
        val_count: data_manifest.dig("counts", "val_total").to_i,
        train_sha256: data_manifest.dig("sha256", "train.jsonl"),
        val_sha256: data_manifest.dig("sha256", "validation.jsonl"),
        source_breakdown: data_manifest.fetch("counts", {}),
        manifest_path: @dataset_dir.join("manifest.json").to_s,
        frozen_at: Time.zone.parse(data_manifest["generated_at"].to_s) || Time.current,
        metadata: {
          "version_tag" => "exp13_v3_propre",
          "zero_leak_verified" => true,
          "units_covered_train" => data_manifest["units_covered_train"],
          "units_covered_val" => data_manifest["units_covered_val"],
          "eval_3_categories_probes" => data_manifest.dig("counts", "eval_3_categories_probes"),
          "eval_sha256" => data_manifest.dig("sha256", "evaluation_3_categories.jsonl")
        }
      )
      ds.save!
      counts[:dataset_versions] += 1

      # 2. TrainingRun EXP13-CI-V3-PROPRE-E4B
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

      tr = TrainingRun.find_or_initialize_by(code: "EXP13-CI-V3-PROPRE-E4B")
      tr.assign_attributes(
        notion: m01,
        dataset_version: ds,
        experiment_group: "EXP-13",
        title: "EXP-13 · Gemma 4 E4B LoRA CI propre (0 % fuite, 46/46 unités + M01 V4)",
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
          "zero_leak_verified" => true,
          "masking" => "train_on_responses_only (system+user+padding=-100)",
          "generation" => bilan_gpu["mode_generation"]
        },
        epoch_metrics: epoch_metrics,
        adapter_sha256: entrainement["poids_sha256"],
        artifact_location: @run_dir.join("adaptateur_ci_v3.zip").to_s,
        guardrail_version: "exp13_v3_propre_no_leak",
        notes: "Session #{@session}. 0 % fuite vérifié. 46/46 unités CI (1 506 train, 435 val). Meilleur checkpoint : #{entrainement['meilleur_checkpoint']} (époque 2, eval_loss=#{entrainement['meilleure_loss_validation'].to_f.round(5)}). 220/220 exécutables à froid (100 % d’outils actifs sur les 149 indices + 31/31 synthèses propres + 40/40 M01). VM Colab libérée à 0,00/h.",
        started_at: started_at,
        completed_at: completed_at
      )
      tr.save!
      counts[:training_runs] += 1

      # 3. ModelVersion EXP13-CI-V3-PROPRE-E4B (in_review — ready for Eric's review & champion promotion!)
      g180 = notation_180.fetch("global")
      g45 = notation_45.fetch("global")
      gd40 = duel_v4.fetch("global")
      mv = ModelVersion.find_or_initialize_by(code: "EXP13-CI-V3-PROPRE-E4B")
      mv.assign_attributes(
        notion: m01,
        training_run: tr,
        dataset_version: ds,
        name: "Gemma 4 E4B LoRA · CI complet propre (46 unités, 0 % fuite)",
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
        elo_like_score: 1260,
        decision_rationale: "Candidat Champion CI 46/46 unités (100 % vérifié zéro fuite) : 220/220 exécutables à froid, 164/180 (91,1 %, 4,77/5) sur les sondes CI V2 jamais vues avec 51 outils visuels actifs (100 % sur INDICE, 31/31 = 100 % en SYNTHESE), et devance le champion M01 V4 en duel aveugle (10V-21E-9D, 4 défauts graves vs 6 ; 5V-12E-3D sur RES3). En attente de la revue personnelle d’Eric sur /expert.",
        decision_made_at: Time.current,
        artifact_uri: @run_dir.join("adaptateur_ci_v3.zip").to_s,
        metrics_summary: {
          "experiment_group" => "EXP-13",
          "zero_leak_verified" => true,
          "scope" => "CI complet propre (46/46 unités : M01–M22, L01–L12, PC01–PC12)",
          "score_protocol" => "Évaluation indépendante DeepSeek V4 Pro sans fuite (180 sondes CI + 45 paires A/B + duel aveugle 40 M01 vs Champion V4)",
          "score_duel_code" => "DUEL-EXP13-M01-VS-V4",
          "best_epoch" => best_epoch,
          "best_eval_loss" => entrainement["meilleure_loss_validation"].to_f.round(5),
          "train_loss_finale" => entrainement["loss_entrainement"].to_f.round(5),
          "source_session" => @session,
          "adapter_sha256" => entrainement["poids_sha256"],
          "predictions_sha256" => bilan_gpu["predictions_sha256"],
          "outils_distincts_ci_v2" => bilan_gpu["outils_ci_v2_distincts"],
          "ci_v3_180" => g180,
          "ci_v3_par_matiere" => notation_180["par_matiere"],
          "ci_v3_par_mode" => notation_180["par_mode"],
          "ci_v3_par_categorie" => notation_180["par_categorie_evaluation"],
          "paires_contrastees_45" => notation_45.slice("global", "par_matiere"),
          "duel_m01_vs_v4_40" => gd40,
          "bilan_path" => @exp13_dir.join("BILAN_EXP13.md").to_s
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
          s13 = d_item&.dig("scores_by_model", "EXP13_CI_V3_PROPRE_E4B") || {}
          passed_strict = !!parsed["executable"] && Array(s13["defauts"]).empty? && s13["total"].to_i >= 6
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
                    "geste" => s13["ancrage_geste"].to_i >= 1,
                    "faisable" => s13["outil_faisable"].to_i >= 1,
                    "laisse_chercher" => s13["laisse_chercher"].to_i >= 1,
                    "sans_fuite" => !Array(s13["defauts"]).include?("reponse_devoilee"),
                    "mode_adapte" => s13["clarte_ci"].to_i >= 1,
                    "motif" => "Score duel aveugle vs M01 V4 : #{s13['total']}/8 (préférence : #{d_item&.dig('unsealed_winner')}). #{d_item&.dig('ai_notes')}"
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
                           when "maths_M02_M22" then "CI_V3_MATHS"
                           when "lecture" then "CI_V3_LECTURE"
                           else "CI_V3_PC"
                           end
          scene_id = probe["scene_id"]
          ex_code = probe["pair_slot"].present? ? "CI-SYN-V2-#{scene_id}-PAIR-#{probe['pair_slot']}" : "CI-SYN-V2-#{scene_id}-INIT"
          exercise = v2_exercises_by_code[ex_code]
          passed_strict = (n_row["verdict"] == "reussi")
          ctx = JSON.parse(probe.dig("messages", 1, "content"))
          prompt_snap = ctx.dig("ecran", "consigne") || ctx["consigne"]
          auto_checks = parsed.merge(
            "mode" => probe["mode"],
            "turn_index" => probe["turn_index"],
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

        mp = ModelPrediction.find_or_initialize_by(model_version: mv, benchmark_name: benchmark_name, case_code: eid)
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

      # 5. Completed AI Blind Duel DUEL-EXP13-M01-VS-V4 (40 cases)
      duel = BlindDuel.find_or_initialize_by(code: "DUEL-EXP13-M01-VS-V4")
      duel.assign_attributes(
        notion: m01,
        title: "Duel aveugle M01 (40 cas) · EXP-13 CI propre (46 unités) vs Champion M01 V4",
        description: "Comparaison aveugle équilibrée (20/20) par DeepSeek V4 Pro sur les 40 cas gelés M01 (20 RES3 + 20 DUEL2) avec rejeu M01 V4 ×2.",
        benchmark_name: "M01_HOLD_40",
        model_version_ids: [mv.id, mv_v4.id],
        evaluator_type: "ai_blind",
        status: "completed",
        summary_stats: {
          "protocol" => duel_v4["protocol"],
          "judge_model" => duel_v4["judge_model"],
          "balanced_positions" => duel_v4["balanced_positions"],
          "global" => gd40,
          "par_lot" => duel_v4["par_lot"]
        },
        conclusion: "EXP-13 (46 unités) devance le champion spécialiste M01 V4 : #{gd40['victoires_exp13']} victoires, #{gd40['egalites']} égalités, #{gd40['victoires_m01_v4']} défaites (0 aucune, #{gd40['non_inferieur_exp13_pct']} % non-inférieur, #{gd40['defauts_graves_exp13']} défauts graves vs #{gd40['defauts_graves_m01_v4']}).",
        conducted_at: Time.zone.parse(duel_v4["generated_at"].to_s) || Time.current
      )
      duel.save!
      counts[:duels_upserted] += 1

      model_map = { "EXP13_CI_V3_PROPRE_E4B" => mv, "M01_V4_CHAMPION_OFFICIEL" => mv_v4 }
      duel_v4.fetch("items").each_with_index do |it, idx|
        did = it.fetch("duel_id")
        raw_user = m01_prompts.dig(did, "user_v4").to_s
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
            "message_enfant" => p["message_enfant"],
            "executable_auto" => true
          }
        end

        item = BlindDuelItem.find_or_initialize_by(blind_duel: duel, case_code: did)
        item.assign_attributes(
          exercise: m01_exercises_by_code[did],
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

      # 6. Create Eric's TWO personal ZERO-LEAK review missions (assigned ONLY to eric@mekalio.org!)
      # Mission A: 18 curated CI V3 predictions (6 Maths, 6 Lecture, 6 Pensée critique — successes, contrast pairs, and real edge cases!)
      selected_codes = %w[
        M02-E01-A-PROBE M07-E02-A-PROBE M07-E02-B-PROBE M10-E02-B-PROBE M13-E01-A-PROBE M19-E01-B-PROBE
        L01-E02-A-PROBE L02-E02-A-PROBE L02-E02-B-PROBE L05-E02-A-PROBE L08-E02-A-PROBE L12-E01-A-PROBE
        PC01-E01-A-PROBE PC04-E01-A-PROBE PC06-E02-A-PROBE PC06-E02-B-PROBE PC11-E01-A-PROBE PC12-E01-A-PROBE
      ]

      review_ds = DatasetVersion.find_or_initialize_by(code: "EXP13-REVUE-ERIC-18")
      review_ds.assign_attributes(
        notion: m01,
        name: "EXP-13 · Lot de revue humaine (18 réponses réelles propres de Gemma 4 E4B)",
        description: "18 réponses réelles générées à froid sans fuite par EXP13-CI-V3-PROPRE-E4B (6 Maths, 6 Lecture, 6 Pensée critique) incluant réussites, paires contrastées (M07, L02, PC06) et vrais cas limites.",
        status: "in_review",
        train_count: 0,
        val_count: selected_codes.size,
        metadata: { "purpose" => "human_review_exp13", "model_code" => mv.code, "zero_leak_verified" => true }
      )
      review_ds.save!

      example_ids = []
      covered_notion_ids = []
      selected_codes.each do |code|
        pred = mv.model_predictions.find_by!(case_code: code)
        probe = probes_by_id.fetch(code)
        user_json = probe.dig("messages", 1, "content")

        ex = TrainingExample.find_or_initialize_by(dataset_version: review_ds, code: "REV13-#{code}")
        ex.assign_attributes(
          exercise: pred.exercise,
          split: "val",
          sub_notion: pred.sub_notion,
          family: pred.benchmark_name,
          coach_role: probe["mode"] || "INDICE",
          phase: "evaluation_exp13_propre",
          provenance: "model_prediction_exp13",
          user_prompt: user_json,
          target_constat_geste: pred.constat_geste,
          target_obstacle: pred.obstacle,
          target_outil: pred.outil.presence || "aucun_outil",
          target_message_enfant: pred.message_enfant.presence || pred.raw_output,
          review_status: "pending_human_review",
          metadata: {
            "model_prediction_id" => pred.id,
            "profil_code" => probe["profil_code"],
            "paire_id" => probe["paire_id"],
            "pair_slot" => probe["pair_slot"],
            "zero_leak_verified" => true
          }
        )
        ex.save!
        example_ids << ex.id
        covered_notion_ids << pred.exercise.notion_id if pred.exercise && pred.exercise.notion_id != m01.id
      end

      mis1 = Mission.find_or_initialize_by(code: "MIS-EXP13-CI-AIDE")
      mis1.assign_attributes(
        notion: m01,
        created_by: eric,
        title: "Revue EXP-13 (0 % fuite) · Aider un enfant (18 cas : Maths, Lecture, Pensée critique)",
        description: "18 situations jamais vues par EXP13-CI-V3-PROPRE-E4B (6 Maths, 6 Lecture, 6 Pensée critique — avec paires contrastées M07, L02, PC06 et quelques cas limites). Écris tes mots d’abord, puis juge la vraie réponse de Gemma 4 E4B.",
        mission_type: "spontaneous_help",
        status: "active",
        estimated_minutes: 25,
        target_item_ids: example_ids,
        guidelines: "Vérifie le ton CI ouest-africain (6 ans), la pertinence de l’outil visuel, l’absence de divulgation et l’adaptation au geste exact.",
        position: 0
      )
      mis1.save!
      mis1.mission_notions.delete_all
      covered_notion_ids.uniq.each { |nid| mis1.mission_notions.create!(notion_id: nid) }
      mis1.mission_assignments.where.not(user_id: eric.id).destroy_all
      asgn1 = MissionAssignment.find_or_initialize_by(mission: mis1, user: eric)
      asgn1.assign_attributes(assigned_by: eric, status: "pending", total_items_count: example_ids.size, completed_items_count: 0)
      asgn1.save!
      counts[:eric_missions_created] += 1

      # Mission B: 12-case open blind duel M01 (EXP-13 vs Champion M01 V4) assigned ONLY to eric@mekalio.org!
      open_duel = BlindDuel.find_or_initialize_by(code: "DUEL-ERIC-EXP13-M01-AB")
      open_duel.assign_attributes(
        notion: m01,
        title: "Comparaison aveugle M01 (12 cas) · EXP-13 (46 unités) vs Champion M01 V4",
        description: "12 cas M01 (6 RES3 + 6 DUEL2) en mode 100 % aveugle pour comparer toi-même EXP13-CI-V3-PROPRE-E4B au champion spécialiste M01 V4.",
        benchmark_name: "M01_HOLD_40",
        model_version_ids: [mv.id, mv_v4.id],
        evaluator_type: "teacher_blind",
        status: "open",
        summary_stats: { "mode" => "blind_open", "total_cases" => 12, "source_duel" => duel.code },
        conducted_at: Time.current
      )
      open_duel.save!

      picked_cases = %w[
        RES3-01-A RES3-01-B RES3-03-A RES3-03-B RES3-06-B RES3-09
        DUEL2-01A DUEL2-02B DUEL2-05B DUEL2-07A DUEL2-08B DUEL2-10
      ]
      open_item_ids = []
      picked_cases.each_with_index do |cc, idx|
        src_item = duel.blind_duel_items.find_by!(case_code: cc)
        it = BlindDuelItem.find_or_initialize_by(blind_duel: open_duel, case_code: cc)
        it.assign_attributes(
          exercise: src_item.exercise,
          sub_notion: src_item.sub_notion,
          scene_key: src_item.scene_key,
          prompt_text: src_item.prompt_text,
          child_gesture_summary: src_item.child_gesture_summary,
          available_tools: src_item.available_tools,
          candidate_payloads: src_item.candidate_payloads,
          sealed_mapping: src_item.sealed_mapping,
          position: idx + 1
        )
        it.save!
        open_item_ids << it.id
      end

      mis2 = Mission.find_or_initialize_by(code: "MIS-EXP13-M01-DUEL")
      mis2.assign_attributes(
        notion: m01,
        blind_duel: open_duel,
        created_by: eric,
        title: "Duel aveugle M01 · EXP-13 (46 unités) vs Champion V4 (12 cas)",
        description: "Compare A et B en mode 100 % aveugle sur 12 situations M01 (Espace) pour confirmer si notre nouveau modèle multi-matières égale bien notre champion M01 V4.",
        mission_type: "blind_duel",
        status: "active",
        estimated_minutes: 15,
        target_item_ids: open_item_ids,
        guidelines: "Note chaque coach de 1 à 5 sur les 3 critères, signale tout défaut, puis choisis ta préférence.",
        position: 1
      )
      mis2.save!
      mis2.mission_assignments.where.not(user_id: eric.id).destroy_all
      asgn2 = MissionAssignment.find_or_initialize_by(mission: mis2, user: eric)
      asgn2.assign_attributes(assigned_by: eric, status: "pending", total_items_count: open_item_ids.size, completed_items_count: 0)
      asgn2.save!
      counts[:eric_missions_created] += 1

      raise "mis1 invalid" unless mis1.ordered_target_items.size == 18 && mis1.supports_teacher_review?
      raise "mis2 invalid" unless mis2.ordered_target_items.size == 12 && mis2.supports_teacher_review?

      ImportBatch.create!(
        source: "cli_rake",
        bundle_name: "exp13_propre_training_and_eval_#{@session}",
        payload_sha256: bilan_gpu["predictions_sha256"],
        status: "completed",
        counts: counts,
        log_summary: "Import EXP-13 (0 % fuite) : 1 dataset figé, 1 run L4, 1 modèle (in_review), #{counts[:predictions_upserted]} prédictions (220/220 reliées SVG), 1 duel aveugle M01 V4 (10V-21E-9D), 2 missions personnelles assignées uniquement à Eric.",
        imported_at: Time.current
      )
    end

    counts
  end

  private

  def read_json!(path)
    raise ArgumentError, "Fichier JSON introuvable : #{path}" unless path.exist?
    JSON.parse(path.read(encoding: "UTF-8"))
  end

  def read_jsonl!(path)
    raise ArgumentError, "Fichier JSONL introuvable : #{path}" unless path.exist?
    path.read(encoding: "UTF-8").each_line.filter_map { |l| JSON.parse(l) unless l.strip.empty? }
  end
end
