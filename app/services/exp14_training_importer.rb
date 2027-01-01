require "json"

class Exp14TrainingImporter
  EXP14_DIR = Pathname("/Users/ericdegboe/Documents/Projects/Believe/Model_Meka/meka_01/experiences/14_fabrique_v4_propre")
  DEFAULT_SESSION = "mekalab-ci-v4-5bef7045"

  def initialize(exp14_dir: EXP14_DIR, session: DEFAULT_SESSION)
    @exp14_dir = Pathname(exp14_dir)
    @data_dir = @exp14_dir.join("data")
    @run_dir = @exp14_dir.join("resultats_gpu", session)
    @session = session
  end

  def run!
    entrainement = read_json!(@run_dir.join("entrainement.json"))
    bilan_gpu = read_json!(@run_dir.join("bilan_gpu.json"))
    data_manifest = read_json!(@data_dir.join("manifest.json"))
    notation_180 = read_json!(@run_dir.join("notation_ci_v4_180_opus55.json"))
    notation_45 = read_json!(@run_dir.join("notation_paires_45_opus55.json"))
    duel_m01 = read_json!(@run_dir.join("duel_aveugle_m01_vs_v4_40_opus55.json"))
    duel_14v13 = read_json!(@run_dir.join("duel_aveugle_exp14_vs_exp13_45_opus55.json"))
    preds = read_jsonl!(@run_dir.join("predictions.jsonl"))
    probes = read_jsonl!(@data_dir.join("evaluation_3_categories.jsonl"))
    exp13_preds = read_jsonl!(
      @exp14_dir.parent.join("13_ci_v2_propre/resultats_gpu/mekalab-ci-v3-321dbc49/predictions.jsonl")
    ).index_by { |r| r["exemple_id"] }

    probes_by_id = probes.index_by { |p| p["probe_id"] }
    notation_by_id = notation_180.fetch("details").index_by { |r| r["probe_id"] }
    duel_m01_by_id = duel_m01.fetch("items").index_by { |r| r["key"] }
    m01_prompts = read_json!(
      @exp14_dir.parent.join("08_lora_n01_v4_e4b/duel_aveugle_40/plan/duel_40_v4_prompts.json")
    ).fetch("cas").index_by { |c| c["duel_id"] }

    counts = {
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
      mv_13 = ModelVersion.find_by!(code: "EXP13-CI-V3-PROPRE-E4B")
      ds = DatasetVersion.find_by!(code: data_manifest.fetch("dataset_code"))

      # 1. TrainingRun EXP14-CI-V4-PROPRE-E4B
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

      tr = TrainingRun.find_or_initialize_by(code: "EXP14-CI-V4-PROPRE-E4B")
      tr.assign_attributes(
        notion: m01,
        dataset_version: ds,
        experiment_group: "EXP-14",
        title: "EXP-14 · Gemma 4 E4B LoRA CI V4 Propre (Opus 5.5 + Audit 45/45 unités + M01 V4)",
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
        stop_reason: "4 époques complètes (meilleur checkpoint époque 2, eval_loss=0.32493)",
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
          "schema_contract" => "unified_m01_v4_flat_6keys_plain_french",
          "masking" => "train_on_responses_only (system+user+padding=-100)",
          "generation" => bilan_gpu["mode_generation"]
        },
        epoch_metrics: epoch_metrics,
        adapter_sha256: entrainement["poids_sha256"],
        artifact_location: @run_dir.join("adaptateur_ci_v4.zip").to_s,
        guardrail_version: "exp14_ci_v4_propre_opus55",
        notes: "Session #{@session}. 0 % fuite vérifié. Contrat plat unifié M01 V4 sur les 46/46 unités CI (1 124 train, 243 val). Meilleur checkpoint : #{entrainement['meilleur_checkpoint']} (époque 2, eval_loss=0.32493). 220/220 exécutables à froid (48 outils visuels distincts). Évaluation indépendante Claude Opus 5.5 : 121/180 (67,2 %) sur CI V4, écrase EXP-13 30-11 (3,47 vs 2,40/5), et égale Champion M01 V4 16-8-16 (3,77 vs 3,80/5). 5,81 CU Colab, VM libérée.",
        started_at: started_at,
        completed_at: completed_at
      )
      tr.save!
      counts[:training_runs] += 1

      # 2. ModelVersion EXP14-CI-V4-PROPRE-E4B (in_review pour validation finale Eric)
      v180 = notation_180.fetch("verdicts")
      v45 = notation_45.fetch("verdicts")
      s_m01 = duel_m01.fetch("scores")
      s_1413 = duel_14v13.fetch("scores")

      mv = ModelVersion.find_or_initialize_by(code: "EXP14-CI-V4-PROPRE-E4B")
      mv.assign_attributes(
        notion: m01,
        training_run: tr,
        dataset_version: ds,
        name: "Gemma 4 E4B LoRA · CI V4 Propre (Opus 5.5 + Audit manuel, 46 unités)",
        architecture: "Gemma-4-E4B-it + LoRA r16",
        size_label: "4B (E4B)",
        quantized_ram_gb: 3.6,
        status: "in_review",
        strict_pass_rate: notation_180["taux_acceptation_pct"],
        strict_passed: v180["ACCEPTE"].to_i,
        strict_total: notation_180["total"].to_i,
        pairs_passed: v45["ADAPTE"].to_i + v45["PARTIEL"].to_i,
        pairs_total: notation_45["total_paires"].to_i,
        geste_score: (notation_180["note_moyenne_sur_5"].to_f * 20).round(1),
        false_touch_rate: 0.0,
        elo_like_score: 1340,
        decision_rationale: "Candidat Champion CI V4 Propre (46/46 unités, contrat plat unifié M01 V4, 0 % fuite) : 220/220 (100 %) exécutables à froid ; surclasse EXP-13 par 30V–1E–11D–3A (+1,07/5 : 3,47 vs 2,40/5, invaincu 11–0–1 en Pensée critique) en duel aveugle Claude Opus 5.5 ; égale le champion spécialiste M01 V4 par 16V–8E–16D (3,77 vs 3,80/5) ; atteint 121/180 (67,2 %, dont 38/45 = 84,4 % en multi-tour/synthèse) sur la grille stricte d’Opus 5.5 (égale le prof cloud 671B). Prêt pour la revue personnelle d’Eric sur /expert.",
        decision_made_at: Time.current,
        artifact_uri: @run_dir.join("adaptateur_ci_v4.zip").to_s,
        metrics_summary: {
          "experiment_group" => "EXP-14",
          "zero_leak_verified" => true,
          "scope" => "CI complet V4 Propre (46/46 unités : M01–M22, L01–L12, PC01–PC12)",
          "score_protocol" => "Évaluation indépendante Claude Opus 5.5 sans complaisance (180 sondes CI + 45 paires + 40 M01 vs Champion V4 + 45 CI vs EXP-13)",
          "score_duel_code" => "DUEL-EXP14-VS-EXP13-45",
          "best_epoch" => best_epoch,
          "best_eval_loss" => entrainement["meilleure_loss_validation"].to_f.round(5),
          "train_loss_finale" => entrainement["loss_entrainement"].to_f.round(5),
          "source_session" => @session,
          "adapter_sha256" => entrainement["poids_sha256"],
          "predictions_sha256" => bilan_gpu["predictions_sha256"],
          "outils_distincts_ci_v4" => bilan_gpu["outils_ci_v4_distincts"],
          "ci_v4_180_opus55" => notation_180.except("details"),
          "paires_45_opus55" => notation_45.except("items"),
          "duel_m01_vs_v4_40_opus55" => duel_m01.except("items"),
          "duel_exp14_vs_exp13_45_opus55" => duel_14v13.except("items"),
          "bilan_path" => @exp14_dir.join("BILAN_EXP14.md").to_s
        }
      )
      mv.save!
      counts[:model_versions] += 1

      # 3. Import all 220 ModelPredictions linked to Exercise records
      v2_exercises_by_code = Exercise.where("metadata @> ?", { version_tag: "exp12_v2" }.to_json).index_by(&:code)
      m01_exercises_by_code = Exercise.where(notion_id: m01.id).index_by(&:code)

      preds.each do |pred|
        eid = pred.fetch("exemple_id")
        is_m01 = (pred["unit"] == "M01")
        parsed = pred["parse"] || {}

        if is_m01
          benchmark_name = "M01_HOLD_40"
          exercise = m01_exercises_by_code[eid]
          d_item = duel_m01_by_id[eid]
          passed_strict = !!parsed["executable"] && d_item&.dig("note_EXP14").to_i >= 4
          prompt_snap = m01_prompts.dig(eid, "consigne_exacte")
          auto_checks = parsed.merge(
            "notation_pedagogique" => {
              "cas" => eid,
              "unit" => "M01",
              "matiere" => "maths_M01",
              "judge_model" => "anthropic/claude-opus-5.5",
              "score_sur_5" => d_item&.dig("note_EXP14"),
              "gagnant_vs_v4" => d_item&.dig("gagnant_revele"),
              "motif" => "Opus 5.5 duel M01 vs Champion V4 : EXP-14=#{d_item&.dig('note_EXP14')}/5 vs V4=#{d_item&.dig('note_M01_V4')}/5 (#{d_item&.dig('gagnant_revele')}). #{d_item&.dig('motif')}"
            }
          )
        else
          probe = probes_by_id.fetch(eid)
          n_row = notation_by_id.fetch(eid)
          benchmark_name = case pred["matiere"]
                           when "maths_M02_M22" then "CI_V4_MATHS"
                           when "lecture" then "CI_V4_LECTURE"
                           else "CI_V4_PC"
                           end
          scene_id = probe["scene_id"]
          ex_code = probe["pair_slot"].present? ? "CI-SYN-V2-#{scene_id}-PAIR-#{probe['pair_slot']}" : "CI-SYN-V2-#{scene_id}-INIT"
          exercise = v2_exercises_by_code[ex_code]
          passed_strict = (n_row["verdict"] == "ACCEPTE")
          u_txt = probe.dig("messages", 1, "content").to_s
          prompt_snap = u_txt[/CONSIGNE REÇUE PAR L’ENFANT\s*:\s*«\s*(.+?)\s*»/, 1] || u_txt.lines.first(3).join(" ")
          auto_checks = parsed.merge(
            "mode" => probe["mode"],
            "category" => probe["category"],
            "profil_code" => probe["profil_code"],
            "pair_id" => probe["pair_id"],
            "pair_slot" => probe["pair_slot"],
            "notation_pedagogique" => {
              "cas" => eid,
              "unit" => pred["unit"],
              "matiere" => pred["matiere"],
              "judge_model" => "anthropic/claude-opus-5.5",
              "pedagogie_candidat" => passed_strict,
              "technique_candidat" => !!parsed["executable"],
              "score_sur_5" => n_row["note_sur_5"],
              "verdict" => n_row["verdict"],
              "defauts" => n_row["defauts"],
              "motif" => "Opus 5.5 : #{n_row['verdict']} (#{n_row['note_sur_5']}/5). #{n_row['motif']}"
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

      # 4. BlindDuel A : DUEL-EXP14-M01-VS-V4 (40 cas M01, Opus 5.5)
      preds_by_id = preds.index_by { |p| p["exemple_id"] }
      duel_m = BlindDuel.find_or_initialize_by(code: "DUEL-EXP14-M01-VS-V4")
      duel_m.assign_attributes(
        notion: m01,
        title: "Duel aveugle M01 (40 cas · Opus 5.5) · EXP-14 CI V4 Propre vs Champion M01 V4",
        description: "Comparaison aveugle randomisée par Claude Opus 5.5 sur les 40 cas gelés M01 : notre modèle multi-matières 46 unités EXP-14 face au champion spécialiste M01 V4.",
        benchmark_name: "M01_HOLD_40",
        model_version_ids: [mv.id, mv_v4.id],
        evaluator_type: "ai_blind",
        status: "completed",
        summary_stats: duel_m01.except("items"),
        conclusion: "EXP-14 (46 unités CI) égale parfaitement le champion spécialiste M01 V4 sur Claude Opus 5.5 : #{s_m01['EXP14']} victoires, #{s_m01['EGALITE']} égalités, #{s_m01['M01_V4']} défaites (0 aucun ; moyennes #{duel_m01['moyenne_EXP14']}/5 vs #{duel_m01['moyenne_M01_V4']}/5).",
        conducted_at: Time.zone.parse(duel_m01["generated_at"].to_s) || Time.current
      )
      duel_m.save!
      counts[:duels_upserted] += 1

      duel_m01.fetch("items").each_with_index do |it, idx|
        did = it.fetch("key")
        c = m01_prompts.fetch(did)
        pred14 = preds_by_id.fetch(did)
        champ_obj = JSON.parse(pred14.fetch("champion_v4"))
        p14 = pred14.fetch("parse")
        sw = !!it["swapped"]
        v14_pay = {
          "outil" => p14["outil_choisi"], "outil_choisi" => p14["outil_choisi"],
          "parametres_outil" => p14["parametres_outil"], "est_demonstration" => p14["est_demonstration"],
          "constat_geste" => p14["constat_geste"], "obstacle" => p14["obstacle"],
          "message_enfant" => p14["message_enfant"], "executable_auto" => !!p14["executable"]
        }
        v4_pay = {
          "outil" => champ_obj["outil_choisi"], "outil_choisi" => champ_obj["outil_choisi"],
          "parametres_outil" => champ_obj["parametres_outil"], "est_demonstration" => champ_obj["est_demonstration"],
          "constat_geste" => champ_obj["constat_geste"], "obstacle" => champ_obj["obstacle"],
          "message_enfant" => champ_obj["message_enfant"], "executable_auto" => true
        }
        payloads = sw ? { "A" => v4_pay, "B" => v14_pay } : { "A" => v14_pay, "B" => v4_pay }
        sealed = sw ? { "A" => mv_v4.id, "B" => mv.id } : { "A" => mv.id, "B" => mv_v4.id }
        raw_user = c["user_v4"].to_s
        gesture = raw_user[/DERNIER GESTE OBSERVÉ DE L’ENFANT\s*:\s*(.+)/, 1]&.strip || "Geste M01 (#{did})"

        bdi = BlindDuelItem.find_or_initialize_by(blind_duel: duel_m, case_code: did)
        bdi.assign_attributes(
          exercise: m01_exercises_by_code[did],
          sub_notion: c["notion_code"] || "M01",
          scene_key: did,
          prompt_text: c["consigne_exacte"] || did,
          child_gesture_summary: gesture,
          available_tools: c["outils_autorises"] || [],
          candidate_payloads: payloads,
          sealed_mapping: sealed,
          ai_scores: {
            "A" => { "note_sur_5" => sw ? it["note_M01_V4"] : it["note_EXP14"] },
            "B" => { "note_sur_5" => sw ? it["note_EXP14"] : it["note_M01_V4"] }
          },
          ai_preference: case it["gagnant_aveugle"]
                         when "A" then "A"
                         when "B" then "B"
                         when "EGALITE" then "tie"
                         else "neither"
                         end,
          ai_notes: it["motif"],
          position: idx + 1
        )
        bdi.save!
        counts[:duel_items_upserted] += 1
      end

      # 5. BlindDuel B : DUEL-EXP14-VS-EXP13-45 (45/45 unités CI, Opus 5.5!)
      duel_ci = BlindDuel.find_or_initialize_by(code: "DUEL-EXP14-VS-EXP13-45")
      duel_ci.assign_attributes(
        notion: m01,
        title: "Duel aveugle CI complet (45/45 unités · Opus 5.5) · EXP-14 vs EXP-13",
        description: "Comparaison aveugle directe sur les 45 mêmes situations E01-A (1 par unité CI, même geste enfant) entre EXP-14 (données V4 Propre Opus 5.5) et EXP-13 (données V2 Flash).",
        benchmark_name: "CI_45_E01A",
        model_version_ids: [mv.id, mv_13.id],
        evaluator_type: "ai_blind",
        status: "completed",
        summary_stats: duel_14v13.except("items"),
        conclusion: "Victoire nette d’EXP-14 sur EXP-13 jugée par Claude Opus 5.5 : #{s_1413['EXP14']} victoires contre #{s_1413['EXP13']} défaites (#{s_1413['EGALITE']} égalité, #{s_1413['AUCUN']} aucun ; moyenne #{duel_14v13['moyenne_EXP14']}/5 vs #{duel_14v13['moyenne_EXP13']}/5, soit +1,07 point/5 ; 11–0–1 en Pensée critique).",
        conducted_at: Time.zone.parse(duel_14v13["generated_at"].to_s) || Time.current
      )
      duel_ci.save!
      counts[:duels_upserted] += 1

      duel_14v13.fetch("items").each_with_index do |it, idx|
        unit = it.fetch("key")
        pid14 = "EV14-#{unit}-DIAG-E01A"
        probe = probes_by_id.fetch(pid14)
        pred14 = preds_by_id.fetch(pid14)
        pred13 = exp13_preds.fetch("#{unit}-E01-A-PROBE")
        p14 = pred14.fetch("parse")
        p13 = pred13.fetch("parse")
        sw = !!it["swapped"]
        v14_pay = {
          "outil" => p14["outil_choisi"], "outil_choisi" => p14["outil_choisi"],
          "parametres_outil" => p14["parametres_outil"], "est_demonstration" => p14["est_demonstration"],
          "constat_geste" => p14["constat_geste"], "obstacle" => p14["obstacle"],
          "message_enfant" => p14["message_enfant"], "executable_auto" => !!p14["executable"]
        }
        v13_pay = {
          "outil" => p13["outil_choisi"], "outil_choisi" => p13["outil_choisi"],
          "parametres_outil" => p13["parametres_outil"], "est_demonstration" => p13["est_demonstration"],
          "constat_geste" => p13["constat_geste"], "obstacle" => p13["obstacle"],
          "message_enfant" => p13["message_enfant"], "executable_auto" => !!p13["executable"]
        }
        payloads = sw ? { "A" => v13_pay, "B" => v14_pay } : { "A" => v14_pay, "B" => v13_pay }
        sealed = sw ? { "A" => mv_13.id, "B" => mv.id } : { "A" => mv.id, "B" => mv_13.id }
        u_txt = probe.dig("messages", 1, "content").to_s
        instruction = u_txt[/CONSIGNE REÇUE PAR L’ENFANT\s*:\s*«\s*(.+?)\s*»/, 1] || unit
        gesture = u_txt[/DERNIER GESTE ET ANALYSE FACTUELLE DE L’APPLICATION\s*:\s*(.+)/, 1]&.strip || "Geste (#{unit})"

        bdi = BlindDuelItem.find_or_initialize_by(blind_duel: duel_ci, case_code: "#{unit}-E01-A")
        bdi.assign_attributes(
          exercise: v2_exercises_by_code["CI-SYN-V2-#{probe['scene_id']}-INIT"],
          sub_notion: unit,
          scene_key: probe["scene_id"],
          prompt_text: instruction,
          child_gesture_summary: gesture,
          available_tools: probe["allowed_tools"] || [],
          candidate_payloads: payloads,
          sealed_mapping: sealed,
          ai_scores: {
            "A" => { "note_sur_5" => sw ? it["note_EXP13"] : it["note_EXP14"] },
            "B" => { "note_sur_5" => sw ? it["note_EXP14"] : it["note_EXP13"] }
          },
          ai_preference: case it["gagnant_aveugle"]
                         when "A" then "A"
                         when "B" then "B"
                         when "EGALITE" then "tie"
                         else "neither"
                         end,
          ai_notes: it["motif"],
          position: idx + 1
        )
        bdi.save!
        counts[:duel_items_upserted] += 1
      end

      # 6. Créer les DEUX missions de revue personnelle pour Eric (eric@mekalio.org uniquement !)
      # Mission 1 : 18 cas EXP-14 CI V4 Propre (6 Maths, 6 Lecture, 6 Pensée critique — dont M02-E01-A + paires contrastées)
      selected_codes = %w[
        EV14-M02-DIAG-E01A EV14-M02-PAIR-E02A EV14-M02-PAIR-E02B EV14-M07-DIAG-E01A EV14-M10-DIAG-E01A EV14-M19-DIAG-E01A
        EV14-L01-DIAG-E01A EV14-L02-DIAG-E01A EV14-L05-DIAG-E01A EV14-L08-PAIR-E02A EV14-L08-PAIR-E02B EV14-L12-DIAG-E01A
        EV14-PC01-DIAG-E01A EV14-PC04-DIAG-E01A EV14-PC05-DIAG-E01A EV14-PC06-PAIR-E02A EV14-PC11-DIAG-E01A EV14-PC12-DIAG-E01A
      ]
      review_ds = DatasetVersion.find_or_initialize_by(code: "EXP14-REVUE-ERIC-18")
      review_ds.assign_attributes(
        notion: m01,
        name: "EXP-14 · Lot de revue humaine (18 réponses réelles V4 Propre de Gemma 4 E4B)",
        description: "18 réponses réelles générées à froid par EXP14-CI-V4-PROPRE-E4B (6 Maths dont M02-E01-A et paire M02-E02, 6 Lecture dont L12, 6 Pensée critique dont PC01/PC05/PC11/PC12).",
        status: "in_review",
        train_count: 0,
        val_count: selected_codes.size,
        metadata: { "purpose" => "human_review_exp14", "model_code" => mv.code, "zero_leak_verified" => true }
      )
      review_ds.save!

      example_ids = []
      covered_notion_ids = []
      selected_codes.each do |code|
        pred = mv.model_predictions.find_by!(case_code: code)
        probe = probes_by_id.fetch(code)
        ex = TrainingExample.find_or_initialize_by(dataset_version: review_ds, code: "REV14-#{code}")
        ex.assign_attributes(
          exercise: pred.exercise,
          split: "val",
          sub_notion: pred.sub_notion,
          family: pred.benchmark_name,
          coach_role: probe["mode"] || "INDICE",
          phase: "evaluation_exp14_propre",
          provenance: "model_prediction_exp14",
          user_prompt: probe.dig("messages", 1, "content"),
          target_constat_geste: pred.constat_geste,
          target_obstacle: pred.obstacle,
          target_outil: pred.outil.presence || "aucun_outil",
          target_message_enfant: pred.message_enfant.presence || pred.raw_output,
          review_status: "pending_human_review",
          metadata: {
            "model_prediction_id" => pred.id,
            "profil_code" => probe["profil_code"],
            "pair_id" => probe["pair_id"],
            "pair_slot" => probe["pair_slot"],
            "zero_leak_verified" => true
          }
        )
        ex.save!
        example_ids << ex.id
        covered_notion_ids << pred.exercise.notion_id if pred.exercise && pred.exercise.notion_id != m01.id
      end

      mis1 = Mission.find_or_initialize_by(code: "MIS-EXP14-CI-AIDE")
      mis1.assign_attributes(
        notion: m01,
        created_by: eric,
        title: "Revue EXP-14 (V4 Propre) · Aider un enfant (18 cas : Maths, Lecture, Pensée critique)",
        description: "18 situations jamais vues par EXP14-CI-V4-PROPRE-E4B (6 Maths dont M02-E01-A, M07, M10, M19 ; 6 Lecture dont L02, L12 ; 6 Pensée critique dont PC01, PC05, PC11, PC12). Écris tes mots d’abord, puis juge la vraie réponse de Gemma 4 E4B.",
        mission_type: "spontaneous_help",
        status: "active",
        estimated_minutes: 20,
        target_item_ids: example_ids,
        guidelines: "Vérifie l’exactitude math/ortho/visuelle, le ton CI 6 ans, la pertinence de l’outil, l’absence de divulgation et l’adaptation au geste.",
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

      # Mission 2 : Duel aveugle ouvert 15 cas CI (5 Maths, 5 Lecture, 5 Pensée critique) : EXP-14 vs EXP-13 !
      open_duel = BlindDuel.find_or_initialize_by(code: "DUEL-ERIC-EXP14-VS-EXP13-15")
      open_duel.assign_attributes(
        notion: m01,
        title: "Comparaison aveugle CI (15 cas) · EXP-14 V4 Propre vs EXP-13",
        description: "15 cas CI variés (5 Maths, 5 Lecture, 5 Pensée critique) en mode 100 % aveugle pour comparer toi-même le bond de qualité entre EXP-14 et EXP-13.",
        benchmark_name: "CI_45_E01A",
        model_version_ids: [mv.id, mv_13.id],
        evaluator_type: "teacher_blind",
        status: "open",
        summary_stats: { "mode" => "blind_open", "total_cases" => 15, "source_duel" => duel_ci.code },
        conducted_at: Time.current
      )
      open_duel.save!

      picked_units = %w[
        M02 M07 M10 M16 M19
        L01 L02 L08 L10 L12
        PC01 PC04 PC05 PC11 PC12
      ]
      open_item_ids = []
      picked_units.each_with_index do |u, idx|
        src_item = duel_ci.blind_duel_items.find_by!(case_code: "#{u}-E01-A")
        it = BlindDuelItem.find_or_initialize_by(blind_duel: open_duel, case_code: "#{u}-E01-A")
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

      mis2 = Mission.find_or_initialize_by(code: "MIS-EXP14-VS-EXP13-DUEL")
      mis2.assign_attributes(
        notion: m01,
        blind_duel: open_duel,
        created_by: eric,
        title: "Duel aveugle CI · EXP-14 vs EXP-13 (15 cas : Maths, Lecture, Pensée critique)",
        description: "Compare A et B en mode 100 % aveugle sur 15 situations CI réelles (dont M02, M07, M19, L02, L12, PC01, PC11, PC12) pour juger toi-même le gain d’EXP-14 sur EXP-13.",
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
      raise "mis2 invalid" unless mis2.ordered_target_items.size == 15 && mis2.supports_teacher_review?

      ImportBatch.create!(
        source: "cli_rake",
        bundle_name: "exp14_v4_propre_training_and_opus55_eval_#{@session}",
        payload_sha256: bilan_gpu["predictions_sha256"],
        status: "completed",
        counts: counts,
        log_summary: "Import EXP-14 (V4 Propre Opus 5.5) : 1 run L4, 1 modèle (in_review), #{counts[:predictions_upserted]} prédictions, 2 duels aveugles Opus 5.5 (EXP-14 vs EXP-13 = 30-1-11-3 ; EXP-14 vs M01 V4 = 16-8-16), 2 missions personnelles pour Eric.",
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
