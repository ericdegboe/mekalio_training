require "json"

class Exp14DialoguesImporter
  EXP14_DIR = Pathname("/Users/ericdegboe/Documents/Projects/Believe/Model_Meka/meka_01/experiences/14_fabrique_v4_propre")

  def initialize(exp14_dir: EXP14_DIR)
    @exp14_dir = Pathname(exp14_dir)
    @conv_dir = @exp14_dir.join("conversations_campagne")
    @data_dir = @exp14_dir.join("data")
    @quarantine_path = @exp14_dir.join("suivi", "quarantaine_antigravity.json")
  end

  def run!
    files = Dir.glob(@conv_dir.join("{train,validation,test}/*.json")).sort
    raise ArgumentError, "Aucun dialogue EXP-14 trouvé dans #{@conv_dir}" if files.empty?

    quarantine_map = if @quarantine_path.exist?
      JSON.parse(@quarantine_path.read(encoding: "UTF-8")).fetch("quarantined_train_dialogues", {})
    else
      {}
    end

    manifest = JSON.parse(@data_dir.join("manifest.json").read(encoding: "UTF-8"))
    counts = {
      dialogues_upserted: 0,
      accepted: 0,
      quarantined_opus: 0,
      quarantined_antigravity: 0,
      dataset_versions_upserted: 0,
      examples_upserted: 0
    }
    dialogues_by_tid = {}

    ApplicationRecord.transaction do
      # 1. Importer les 986 dialogues simulés EXP-14 (DeepSeek V4 Pro + Claude Opus 5.5 + audit Antigravity)
      files.each do |file|
        rec = JSON.parse(File.read(file, encoding: "UTF-8"))
        notion = find_ci_notion!(rec.fetch("unit"))
        exercise = find_v2_exercise(notion, rec)
        v_opus = rec["verification_opus"] || {}
        opus_ok = v_opus["verdict"] == "ACCEPTE" && v_opus["note_sur_5"].to_i >= 4
        q_reason = quarantine_map[rec["id"]]
        final_ok = opus_ok && q_reason.blank?

        normalized_turns = Array(rec["tours"]).map do |t|
          if t["role"] == "enfant"
            t.merge(
              "fait_observe" => "#{t['child_answer']} (#{t['telemetry']})",
              "statut_app" => t["outcome"]
            )
          else
            t.merge("statut_app" => t["mode"])
          end
        end

        iss = rec["issue"] || {}
        issue_label = if iss["demonstration"]
          "Démonstration guidée · #{iss['reussi'] ? 'réussi' : 'clôturé'}"
        elsif iss["reussi"]
          "Réussite aidée (#{iss['aides']} aide#{iss['aides'].to_i > 1 ? 's' : ''})"
        else
          "Non résolu (#{iss['aides']} aide#{iss['aides'].to_i > 1 ? 's' : ''})"
        end
        enriched_outcome = iss.merge(
          "issue_pedagogique" => issue_label,
          "nb_aides_coach" => iss["aides"].to_i,
          "note_opus_5_5" => v_opus["note_sur_5"]
        )

        review_summary = [
          "Opus 5.5 : #{v_opus['verdict']} (#{v_opus['note_sur_5']}/5) — #{v_opus['motif']}",
          (q_reason.present? ? "Quarantaine Antigravity (Étage 3) : #{q_reason}" : nil)
        ].compact.join(" | ")

        code = "CI-SYN-V4-#{rec.fetch('id')}"
        dlg = SimulatedDialogue.find_or_initialize_by(code: code)
        dlg.assign_attributes(
          notion: notion,
          exercise: exercise,
          family: exercise&.family,
          sub_notion: exercise&.sub_notion,
          pair_id: rec["is_contrast_pair"] ? "#{rec['scene_id']}-PAIR" : nil,
          pair_type: rec["is_contrast_pair"] ? rec["id"].split("-").last : nil,
          simulated_error_summary: "#{rec['profil_code']} · V4 Pro + Opus 5.5",
          initial_prompt: exercise&.metadata&.dig("consigne") || exercise&.prompt_text,
          available_tools: exercise&.available_tools || [],
          generator_model: rec.dig("modeles", "coach"),
          child_model: rec.dig("modeles", "enfant"),
          validator_model: rec.dig("modeles", "juge"),
          teacher_isolation_verified: true,
          deterministic_verdict: "ok",
          ai_review_verdict: q_reason.present? ? "QUARANTAINE_ANTIGRAVITY" : v_opus["verdict"],
          ai_review_summary: review_summary,
          ai_review_details: v_opus.merge("antigravity_quarantine" => q_reason),
          final_status: final_ok ? "accepted" : "quarantined",
          ready_for_sft: final_ok && %w[train validation].include?(rec["split"]),
          outcome_summary: enriched_outcome,
          turns: normalized_turns,
          attempts_count: Array(rec["tours"]).count { |t| t["role"] == "enfant" },
          metadata: {
            "version_tag" => "exp14_v4_propre",
            "scene_id" => rec["scene_id"],
            "split" => rec["split"],
            "profil_code" => rec["profil_code"],
            "tool_id" => rec["tool_id"],
            "reprises_deterministes" => rec["reprises_deterministes"],
            "ids_appel_locaux" => rec["ids_appel_locaux"]
          }
        )
        dlg.save!
        dialogues_by_tid[rec["id"]] = dlg
        counts[:dialogues_upserted] += 1
        if final_ok
          counts[:accepted] += 1
        elsif q_reason.present?
          counts[:quarantined_antigravity] += 1
        else
          counts[:quarantined_opus] += 1
        end
      end

      # 2. Créer le DatasetVersion maître gelé EXP14-CI-V4-PROPRE-SFT (contrat plat M01 V4 unifié)
      m01 = Notion.find_by!(code: "M01")
      ds = DatasetVersion.find_or_initialize_by(code: manifest.fetch("dataset_code"))
      ds.assign_attributes(
        notion: m01,
        name: "EXP-14 · Dataset SFT CI V4 Propre (DeepSeek V4 Pro + Opus 5.5 + Audit Antigravity)",
        description: "Jeu SFT 100 % unifié au contrat M01 V4 (français clair + JSON plat 6 clés + 0 % fuite) : 886 exemples CI V4 Pro validés par Claude Opus 5.5 et audités manuellement sur les 45/45 unités + 238 rejeu M01 V4 ×2 (1 124 train / 243 val / 180 sondes test 3 catégories).",
        status: "frozen",
        train_count: manifest.dig("counts", "train_total").to_i,
        val_count: manifest.dig("counts", "validation_total").to_i,
        train_sha256: manifest.dig("files", "train.jsonl", "sha256"),
        val_sha256: manifest.dig("files", "validation.jsonl", "sha256"),
        source_breakdown: manifest.fetch("counts", {}),
        manifest_path: @data_dir.join("manifest.json").to_s,
        frozen_at: Time.zone.parse(manifest["generated_at"].to_s) || Time.current,
        metadata: {
          "version_tag" => "exp14_v4_propre",
          "schema_contract" => manifest["schema_contract"],
          "teacher_model" => manifest["teacher_model"],
          "judge_model" => manifest["judge_model"],
          "manual_audit_stage3" => manifest["manual_audit_stage3"],
          "zero_leakage_checks" => manifest["zero_leakage_checks"],
          "eval_sha256" => manifest.dig("files", "evaluation_3_categories.jsonl", "sha256")
        }
      )
      ds.save!
      counts[:dataset_versions_upserted] += 1

      # 3. Importer les TrainingExample reliés (train + val)
      { "train" => "train.jsonl", "val" => "validation.jsonl" }.each do |sp, fn|
        @data_dir.join(fn).read(encoding: "UTF-8").each_line.with_index do |line, idx|
          next if line.strip.empty?
          item = JSON.parse(line)
          tid = item["trajectoire_id"]
          dlg = dialogues_by_tid[tid]
          ex_code = item["exemple_id"].presence || "EXP14-#{sp.upcase}-#{idx + 1}"
          assistant_raw = JSON.parse(item.dig("messages", 2, "content") || "{}") rescue {}

          te = TrainingExample.find_or_initialize_by(dataset_version: ds, code: ex_code)
          te.assign_attributes(
            simulated_dialogue: dlg,
            exercise: dlg&.exercise,
            split: sp,
            sub_notion: dlg&.sub_notion,
            family: dlg&.family,
            coach_role: item["mode"],
            phase: "initial",
            provenance: item["source"].to_s.start_with?("m01_v4") ? "m01_v4_replay" : "exp14_v4_pro_opus55",
            user_prompt: item.dig("messages", 1, "content"),
            target_constat_geste: assistant_raw["constat_geste"],
            target_obstacle: assistant_raw["obstacle"],
            target_outil: assistant_raw["outil_choisi"],
            target_message_enfant: assistant_raw["message_enfant"],
            target_raw: assistant_raw,
            review_status: item["source"].to_s.start_with?("m01_v4") ? "champion_m01_v4" : "verified_opus55_antigravity",
            metadata: {
              "unit" => item["unit"],
              "scene_id" => item["scene_id"],
              "judge_note" => item["judge_note"],
              "est_demonstration" => assistant_raw["est_demonstration"]
            }
          )
          te.save!
          counts[:examples_upserted] += 1
        end
      end
    end

    counts
  end

  private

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

  def find_v2_exercise(notion, rec)
    sid = rec.fetch("scene_id")
    slot = rec.fetch("id").split("-").last
    if rec["is_contrast_pair"] && %w[validation test].include?(rec["split"])
      notion.exercises.find_by(code: "CI-SYN-V2-#{sid}-PAIR-#{slot}") ||
        notion.exercises.find_by(code: "CI-SYN-V2-#{sid}-INIT")
    else
      notion.exercises.find_by(code: "CI-SYN-V2-#{sid}-INIT")
    end
  end
end
