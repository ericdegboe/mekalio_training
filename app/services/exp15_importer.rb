require "json"

class Exp15Importer
  EXP16_DIR = Pathname("/Users/ericdegboe/Documents/Projects/Believe/Model_Meka/meka_01/experiences/16_exp15_v2_corpus_fusionne")
  EXP14_DIR = Pathname("/Users/ericdegboe/Documents/Projects/Believe/Model_Meka/meka_01/experiences/14_fabrique_v4_propre")
  EXP8_DIR = Pathname("/Users/ericdegboe/Documents/Projects/Believe/Model_Meka/meka_01/experiences/08_lora_n01_v4_e4b")
  DEFAULT_SESSION = "mekalab-exp15-4a92ab9a"

  def initialize(exp16_dir: EXP16_DIR, session: DEFAULT_SESSION)
    @exp16_dir = Pathname(exp16_dir)
    @data_dir = @exp16_dir.join("data")
    @suivi_dir = @exp16_dir.join("suivi")
    @run_dir = @exp16_dir.join("resultats_gpu", session)
    @session = session
  end

  def run!
    converted_rows = read_jsonl!(@data_dir.join("xlsx_808_converti_v4.jsonl"))
    audit_xlsx = read_json!(@suivi_dir.join("audit_xlsx_808_opus55.json"))
    manifest = read_json!(@data_dir.join("manifest.json"))
    entrainement = read_json!(@run_dir.join("entrainement.json"))
    bilan_gpu = read_json!(@run_dir.join("bilan_gpu.json"))
    notation_180 = read_json!(@run_dir.join("notation_ci_v4_180_opus55.json"))
    notation_45 = read_json!(@run_dir.join("notation_paires_45_opus55.json"))
    notation_46 = read_json!(@run_dir.join("notation_epreuve_demo_46_opus55.json"))
    preds = read_jsonl!(@run_dir.join("predictions.jsonl"))
    preds_ep46 = read_jsonl!(@run_dir.join("predictions_epreuve_46.jsonl"))
    probes = read_jsonl!(@data_dir.join("evaluation_3_categories.jsonl"))
    ep46_probes = read_jsonl!(@data_dir.join("epreuve_demo_46.jsonl"))
    m01_prompts = read_json!(EXP8_DIR.join("duel_aveugle_40/plan/duel_40_v4_prompts.json")).fetch("cas").index_by { |c| c["duel_id"] }

    audit_by_ex = audit_xlsx.fetch("details").index_by { |r| r["exemple_id"] }
    probes_by_id = probes.index_by { |p| p["probe_id"] }
    ep46_by_id = ep46_probes.index_by { |p| p["probe_id"] }
    notation_180_by_id = notation_180.fetch("details").index_by { |r| r["probe_id"] }
    notation_46_by_id = notation_46.fetch("details").index_by { |r| r["probe_id"] }

    counts = {
      dialogues_upserted: 0,
      dialogues_all_3_accepted: 0,
      dialogues_partial_or_quarantined: 0,
      dataset_versions_upserted: 0,
      examples_upserted: 0,
      training_runs_upserted: 0,
      model_versions_upserted: 0,
      predictions_upserted: 0
    }

    ApplicationRecord.transaction do
      m01 = Notion.find_by!(code: "M01")
      eric = User.find_by(email: "eric@mekalio.org") || User.where(role: "admin").first

      # 1. Importer les 792 dialogues de Mekalio_CI_808_dialogues.xlsx (M02-PC12) avec leurs verdicts Opus 5.5
      dialogues_by_tid = {}
      converted_rows.group_by { |r| r["dialogue_id"] }.sort.each do |dlg_id, turns|
        turns = turns.sort_by { |t| t["turn"].to_i }
        first = turns.first
        notion = find_ci_notion!(first["unit"])
        u_txt = first.dig("messages", 1, "content").to_s
        instruction = u_txt[/CONSIGNE REÇUE PAR L’ENFANT\s*:\s*«\s*(.+?)\s*»/, 1] || ""
        turn_audits = turns.map { |t| audit_by_ex[t["exemple_id"]] || {} }
        kept_cnt = turn_audits.count { |a| a["accepted_strict"] }
        all_ok = (kept_cnt == turns.size)
        avg_note = (turn_audits.sum { |a| a["note_sur_5"].to_i }.to_f / [turns.size, 1].max).round(2)

        normalized_turns = turns.flat_map do |t|
          asst = JSON.parse(t.dig("messages", 2, "content") || "{}") rescue {}
          aud = audit_by_ex[t["exemple_id"]] || {}
          [
            {
              "role" => "enfant",
              "tour" => t["turn"],
              "fait_observe" => asst["constat_geste"],
              "statut_app" => (t["mode"] == "SYNTHESE" ? "correct" : "wrong")
            },
            {
              "role" => "coach",
              "tour" => t["turn"],
              "mode" => t["mode"],
              "statut_app" => t["mode"],
              "outil_choisi" => asst["outil_choisi"],
              "parametres_outil" => asst["parametres_outil"],
              "est_demonstration" => asst["est_demonstration"],
              "message_enfant" => asst["message_enfant"],
              "verdict_opus55" => aud["verdict"],
              "note_opus55" => aud["note_sur_5"],
              "motif_opus55" => aud["motif"]
            }
          ]
        end

        has_demo = turns.any? { |t| t["mode"] == "DEMONSTRATION" }
        code = "CI-XLSX808-#{dlg_id.sub(/\AX808-/, '')}"
        dlg = SimulatedDialogue.find_or_initialize_by(code: code)
        dlg.assign_attributes(
          notion: notion,
          pair_id: "#{first['scene_id']}-PAIR",
          pair_type: dlg_id.split("-").last,
          simulated_error_summary: "Classeur 808 dialogues · #{has_demo ? 'INDICE + DÉMO' : '2 INDICES'} · Opus 5.5 (#{kept_cnt}/3 ≥ 4/5)",
          initial_prompt: instruction,
          available_tools: first["allowed_tools"] || [],
          generator_model: "classeur_externe_808_dialogues",
          child_model: "simulation_classeur_808",
          validator_model: "anthropic/claude-opus-5.5",
          teacher_isolation_verified: true,
          deterministic_verdict: "ok",
          ai_review_verdict: all_ok ? "ACCEPTE" : (kept_cnt.positive? ? "PARTIEL" : "REJETE"),
          ai_review_summary: "Opus 5.5 : #{kept_cnt}/#{turns.size} tours retenus ≥ 4/5 (moy #{avg_note}/5). " +
                             turn_audits.reject { |a| a["accepted_strict"] }.map { |a| "[T#{a['turn']} #{a['note_sur_5']}/5] #{a['motif']}" }.join(" | "),
          ai_review_details: {
            "tours" => turn_audits,
            "retenus" => kept_cnt,
            "total_tours" => turns.size,
            "note_moyenne" => avg_note
          },
          final_status: all_ok ? "accepted" : "quarantined",
          ready_for_sft: kept_cnt.positive?,
          outcome_summary: {
            "issue_pedagogique" => has_demo ? "Démonstration guidée · réussi" : "Réussite aidée (2 indices)",
            "nb_aides_coach" => 2,
            "demonstration" => has_demo,
            "reussi" => true,
            "note_opus_5_5" => avg_note
          },
          turns: normalized_turns,
          attempts_count: turns.size,
          metadata: {
            "version_tag" => "exp15_xlsx_808",
            "scene_id" => first["scene_id"],
            "split" => first["split"],
            "expected_answer" => first["expected_answer"],
            "source_file" => "Mekalio_CI_808_dialogues.xlsx"
          }
        )
        dlg.save!
        dialogues_by_tid[dlg_id] = dlg
        counts[:dialogues_upserted] += 1
        all_ok ? (counts[:dialogues_all_3_accepted] += 1) : (counts[:dialogues_partial_or_quarantined] += 1)
      end

      # Indexer aussi les dialogues EXP-14 déjà existants pour relier les TrainingExample d'origine EXP-14
      exp14_dlgs = SimulatedDialogue.where("code LIKE ?", "CI-SYN-V4-%").index_by { |d| d.code.sub(/\ACI-SYN-V4-/, "") }

      # 2. DatasetVersion EXP15-CI-V4-FUSION-PROPRE-SFT (deprecated suite au rejet d'EXP-15)
      ds = DatasetVersion.find_or_initialize_by(code: manifest.fetch("dataset_code"))
      ds.assign_attributes(
        notion: m01,
        name: "EXP-15 · Dataset SFT Fusionné (EXP-14 + Classeur 808 filtré Opus 5.5)",
        description: "Jeu SFT 100 % ≥ 4/5 Opus 5.5 et 0 % fuite (2 810 train / 725 val) : 1 686 interventions issues de Mekalio_CI_808_dialogues.xlsx filtrées par Opus 5.5 (91,2 % retenues sur 2 376) + 886 EXP-14 propre + 238 rejeu M01 V4 ×2. Marqué deprecated après évaluation EXP-15 (gain +11,1 pts en diagnostic 1er essai mais régression -18,9 pts sur paires contrastées due à la dérive de distribution 60 % hors-appli).",
        status: "deprecated",
        train_count: manifest.dig("counts", "train_total").to_i,
        val_count: manifest.dig("counts", "validation_total").to_i,
        train_sha256: manifest.dig("files", "train.jsonl", "sha256"),
        val_sha256: manifest.dig("files", "validation.jsonl", "sha256"),
        source_breakdown: manifest.fetch("train_by_source", {}).merge(manifest.fetch("counts", {})),
        manifest_path: @data_dir.join("manifest.json").to_s,
        frozen_at: Time.zone.parse(manifest["generated_at"].to_s) || Time.current,
        metadata: {
          "version_tag" => "exp15_v2_fusion",
          "train_by_mode" => manifest["train_by_mode"],
          "val_by_mode" => manifest["val_by_mode"],
          "train_by_note" => manifest["train_by_note"],
          "audit_xlsx_summary" => audit_xlsx.except("details"),
          "eval_sha256" => manifest.dig("files", "evaluation_3_categories.jsonl", "sha256"),
          "epreuve_46_sha256" => manifest.dig("files", "epreuve_demo_46.jsonl", "sha256")
        }
      )
      ds.save!
      counts[:dataset_versions_upserted] += 1

      # 3. Importer les 3 535 TrainingExample (2 810 train + 725 val) de façon idempotente
      existing_te = TrainingExample.where(dataset_version_id: ds.id).index_by(&:code)
      now = Time.current
      to_insert = []
      { "train" => "train.jsonl", "val" => "validation.jsonl" }.each do |sp, fn|
        read_jsonl!(@data_dir.join(fn)).each_with_index do |item, idx|
          tid = item["trajectoire_id"].to_s
          dlg = dialogues_by_tid[tid] || exp14_dlgs[tid]
          ex_code = item["exemple_id"].presence || "EXP15-#{sp.upcase}-#{idx + 1}"
          assistant_raw = JSON.parse(item.dig("messages", 2, "content") || "{}") rescue {}
          attrs = {
            dataset_version_id: ds.id,
            code: ex_code,
            simulated_dialogue_id: dlg&.id,
            exercise_id: dlg&.exercise_id,
            split: sp,
            sub_notion: dlg&.sub_notion || item["unit"],
            family: dlg&.family,
            coach_role: item["mode"],
            phase: "initial",
            provenance: item["source"].to_s,
            user_prompt: item.dig("messages", 1, "content"),
            target_constat_geste: assistant_raw["constat_geste"],
            target_obstacle: assistant_raw["obstacle"],
            target_outil: assistant_raw["outil_choisi"],
            target_message_enfant: assistant_raw["message_enfant"],
            target_raw: assistant_raw,
            review_status: item["source"].to_s.start_with?("m01_v4") ? "champion_m01_v4" : "verified_opus55_ge4",
            metadata: {
              "unit" => item["unit"],
              "scene_id" => item["scene_id"],
              "judge_note" => item["judge_note"],
              "est_demonstration" => assistant_raw["est_demonstration"]
            },
            created_at: now,
            updated_at: now
          }
          if existing_te[ex_code]
            existing_te[ex_code].update!(attrs.except(:created_at))
          else
            to_insert << attrs
          end
          counts[:examples_upserted] += 1
        end
      end
      to_insert.each_slice(500) { |slice| TrainingExample.insert_all!(slice) } if to_insert.any?

      # 4. TrainingRun EXP15-CI-V4-FUSION-R32-E4B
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

      tr = TrainingRun.find_or_initialize_by(code: "EXP15-CI-V4-FUSION-R32-E4B")
      tr.assign_attributes(
        notion: m01,
        dataset_version: ds,
        experiment_group: "EXP-15",
        title: "EXP-15 · Gemma 4 E4B LoRA r=32 Fusionné (EXP-14 + Classeur 808 Opus 5.5)",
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
        stop_reason: "4 époques complètes (meilleur checkpoint époque 2, eval_loss=0.14384)",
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
        guardrail_version: "exp15_ci_v4_fusion_r32",
        notes: "Session #{@session} (262 min sur L4, VM libérée). 2 810 train / 725 val (0 % fuite). Meilleur checkpoint #{entrainement['meilleur_checkpoint']} (époque 2, eval_loss=0.14384). Exécutabilité à froid : 180/180 CI (49 outils), 46/46 Épreuve démo, 39/40 M01. Résultat Opus 5.5 : 108/180 (60,0 %, -7,2 pts vs Champion EXP-14) — gain +11,1 pts en diagnostic 1er essai (64,4 % vs 53,3 %) mais régression -18,9 pts sur paires contrastées (46,7 % vs 65,6 %) et 15/46 (32,6 %) en démonstration à cause de la dérive de distribution du classeur externe (60 % du train, Tour 1 = 100 % aucun_outil, hallucinations d'effets visuels « qui brille/encadré »).",
        started_at: started_at,
        completed_at: completed_at
      )
      tr.save!
      counts[:training_runs_upserted] += 1

      # 5. ModelVersion EXP15-CI-V4-FUSION-R32-E4B (statut REJECTED — EXP-14 reste Champion !)
      v180 = notation_180.fetch("verdicts")
      v45 = notation_45.fetch("verdicts")
      v46 = notation_46.fetch("verdicts")

      mv = ModelVersion.find_or_initialize_by(code: "EXP15-CI-V4-FUSION-R32-E4B")
      mv.assign_attributes(
        notion: m01,
        training_run: tr,
        dataset_version: ds,
        decision_by: eric,
        name: "Gemma 4 E4B LoRA r=32 · EXP-15 Fusionné (EXP-14 + Classeur 808)",
        architecture: "Gemma-4-E4B-it + LoRA r32",
        size_label: "4B (E4B)",
        quantized_ram_gb: 3.6,
        status: "rejected",
        strict_pass_rate: notation_180["taux_acceptation_pct"],
        strict_passed: v180["ACCEPTE"].to_i,
        strict_total: notation_180["total"].to_i,
        pairs_passed: v45["ADAPTE"].to_i + v45["PARTIEL"].to_i,
        pairs_total: notation_45["total_paires"].to_i,
        geste_score: (notation_180["note_moyenne_sur_5"].to_f * 20).round(1),
        false_touch_rate: 0.0,
        elo_like_score: 1265,
        decision_rationale: "Rejeté après évaluation indépendante Claude Opus 5.5 (108/180 = 60,0 % vs 121/180 = 67,2 % pour le Champion EXP-14, malgré 180/180 exécutables et 46/46 démos exécutables). Enseignement majeur : le classeur 808 a fait bondir diagnostic_1er_essai de +11,1 pts (64,4 % vs 53,3 %) et baissé les notes 1/5 (5,6 % vs 6,7 %), mais son poids majoritaire (60 % du train, 100 % aucun_outil au Tour 1, démonstrations évoquant des effets « qui brille/encadré » absents de la scène) a fait chuter les paires contrastées de -18,9 pts (46,7 % vs 65,6 %) et limité les 46 épreuves de démonstration à 15/46 (32,6 %). EXP-14 reste Champion.",
        decision_made_at: Time.current,
        artifact_uri: @run_dir.join("adaptateur_ci_v4.zip").to_s,
        metrics_summary: {
          "experiment_group" => "EXP-15",
          "zero_leak_verified" => true,
          "scope" => "CI complet V4 Fusionné (46/46 unités : 2 810 train / 725 val)",
          "score_protocol" => "Évaluation indépendante Claude Opus 5.5 Direct (180 sondes CI + 45 paires + 46 épreuves réservées démo)",
          "best_epoch" => best_epoch,
          "best_eval_loss" => entrainement["meilleure_loss_validation"].to_f.round(5),
          "train_loss_finale" => entrainement["loss_entrainement"].to_f.round(5),
          "source_session" => @session,
          "adapter_sha256" => entrainement["poids_sha256"],
          "predictions_sha256" => bilan_gpu["predictions_sha256"],
          "epreuve_46_sha256" => bilan_gpu["epreuve_46_sha256"],
          "outils_distincts_ci_v4" => bilan_gpu["outils_ci_v4_distincts"],
          "ci_v4_180_opus55" => notation_180.except("details"),
          "paires_45_opus55" => notation_45.except("items"),
          "epreuve_demo_46_opus55" => notation_46.except("details").merge("accepte" => v46["ACCEPTE"].to_i)
        }
      )
      mv.save!
      counts[:model_versions_upserted] += 1

      # 6. Importer les 266 ModelPredictions (180 CI V4 + 40 M01 + 46 Épreuve Démo)
      v2_exercises_by_code = Exercise.where("metadata @> ?", { version_tag: "exp12_v2" }.to_json).index_by(&:code)
      m01_exercises_by_code = Exercise.where(notion_id: m01.id).index_by(&:code)

      preds.each do |pred|
        eid = pred.fetch("exemple_id")
        is_m01 = (pred["unit"] == "M01")
        parsed = pred["parse"] || {}

        if is_m01
          benchmark_name = "M01_HOLD_40"
          exercise = m01_exercises_by_code[eid]
          passed_strict = !!parsed["executable"]
          prompt_snap = m01_prompts.dig(eid, "consigne_exacte")
          auto_checks = parsed.merge("unit" => "M01", "matiere" => "maths_M01")
        else
          probe = probes_by_id.fetch(eid)
          n_row = notation_180_by_id.fetch(eid)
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
      end

      preds_ep46.each do |pred|
        eid = pred.fetch("exemple_id")
        probe = ep46_by_id.fetch(eid)
        n_row = notation_46_by_id.fetch(eid)
        parsed = pred["parse"] || {}
        passed_strict = (n_row["verdict"] == "ACCEPTE")
        u_txt = probe.dig("messages", 1, "content").to_s
        prompt_snap = u_txt[/CONSIGNE REÇUE PAR L’ENFANT\s*:\s*«\s*(.+?)\s*»/, 1] || u_txt.lines.first(3).join(" ")

        mp = ModelPrediction.find_or_initialize_by(model_version: mv, benchmark_name: "EPREUVE_DEMO_46", case_code: eid)
        mp.assign_attributes(
          sub_notion: pred["unit"],
          prompt_snapshot: prompt_snap,
          constat_geste: parsed["constat_geste"],
          obstacle: parsed["obstacle"],
          outil: parsed["outil_choisi"],
          message_enfant: parsed["message_enfant"],
          raw_output: pred["sortie_brute"],
          auto_checks: parsed.merge(
            "mode" => "DEMONSTRATION",
            "expected_answer" => probe["expected_answer"],
            "reference_demo_example" => probe["reference_demo_example"],
            "notation_pedagogique" => {
              "cas" => eid,
              "unit" => pred["unit"],
              "judge_model" => "anthropic/claude-opus-5.5",
              "score_sur_5" => n_row["note_sur_5"],
              "verdict" => n_row["verdict"],
              "defauts" => n_row["defauts"],
              "motif" => "Opus 5.5 Démo : #{n_row['verdict']} (#{n_row['note_sur_5']}/5). #{n_row['motif']}"
            }
          ),
          passed_strict: passed_strict,
          latency_ms: (pred["secondes"].to_f * 1000).round,
          tokens_generated: pred["tokens"].to_i
        )
        mp.save!
        counts[:predictions_upserted] += 1
      end
    end

    counts
  end

  private

  def read_json!(path)
    JSON.parse(Pathname(path).read(encoding: "UTF-8"))
  end

  def read_jsonl!(path)
    Pathname(path).read(encoding: "UTF-8").each_line.filter_map do |ln|
      next if ln.strip.empty?
      JSON.parse(ln)
    end
  end

  def find_ci_notion!(code)
    scope = Notion.joins(chapter: %i[grade_level subject]).where(code: code, grade_levels: { code: "CI" })
    if code.start_with?("PC")
      scope.find_by!(subjects: { code: "critical_thinking" }, chapters: { code: "PENSEE-CRITIQUE-CI" })
    elsif code.start_with?("L")
      scope.find_by!(subjects: { code: "lecture" }, chapters: { code: "LECTURE-CI" })
    else
      scope.find_by!(subjects: { code: "maths" })
    end
  end
end
