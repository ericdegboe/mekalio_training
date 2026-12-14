require "json"

class Exp12DialoguesImporter
  EXP12_DIR = Pathname("/Users/ericdegboe/Documents/Projects/Believe/Model_Meka/meka_01/experiences/12_maths_ci_v2_outils")
  CONV_DIR = EXP12_DIR.join("conversations")
  DATASET_DIR = EXP12_DIR.join("dataset")

  def initialize(exp12_dir: EXP12_DIR)
    @exp12_dir = Pathname(exp12_dir)
    @conv_dir = @exp12_dir.join("conversations")
    @dataset_dir = @exp12_dir.join("dataset")
  end

  def run!
    files = Dir.glob(@conv_dir.join("{train,validation,test}/*.json")).sort
    raise ArgumentError, "Aucun dialogue généré trouvé dans #{@conv_dir}" if files.empty?

    counts = { dialogues_upserted: 0, accepted: 0, quarantined: 0, datasets_upserted: 0, examples_upserted: 0 }
    dialogues_by_tid = {}

    ApplicationRecord.transaction do
      files.each do |file|
        rec = JSON.parse(File.read(file, encoding: "UTF-8"))
        notion = find_ci_notion!(rec.fetch("unit"))
        exercise = find_v2_exercise(notion, rec)
        accepted = rec.dig("verification_ia", "verdict") == "ACCEPTE"

        normalized_turns = Array(rec["tours"]).map do |t|
          if t["role"] == "enfant"
            t.merge(
              "fait_observe" => "#{t['child_answer']} (#{t['telemetry']})",
              "statut_app" => t["outcome"]
            )
          else
            t.merge(
              "statut_app" => t["mode"],
              "etat_visuel_apres_action" => t["visual_diff"]
            )
          end
        end
        iss = rec["issue"] || {}
        issue_label = if iss["direct"]
          "Réussite directe"
        elsif iss["demonstration_utilisee"]
          "Démonstration puis transfert #{iss['geste_juste_sur_carte_neuve'] ? 'réussi' : 'à reprendre'}"
        else
          "Réussite aidée (#{iss['aides']} aide#{iss['aides'].to_i > 1 ? 's' : ''}) · transfert #{iss['geste_juste_sur_carte_neuve'] ? 'réussi' : 'à reprendre'}"
        end
        enriched_outcome = iss.merge(
          "issue_pedagogique" => issue_label,
          "reussi_seul_ensuite" => !!iss["geste_juste_sur_carte_neuve"],
          "nb_aides_coach" => iss["aides"].to_i
        )

        code = "CI-SYN-V2-#{rec.fetch('id')}"
        dlg = SimulatedDialogue.find_or_initialize_by(code: code)
        dlg.assign_attributes(
          notion: notion,
          exercise: exercise,
          family: exercise&.family,
          sub_notion: exercise&.sub_notion,
          pair_id: rec["is_contrast_pair"] ? "#{rec['scene_id']}-PAIR" : nil,
          pair_type: rec["is_contrast_pair"] ? rec["id"].split("-").last : nil,
          simulated_error_summary: "#{rec['profil_nom']} (#{rec['profil_code']})",
          initial_prompt: exercise&.metadata&.dig("consigne") || exercise&.prompt_text,
          available_tools: exercise&.available_tools || [],
          generator_model: rec.dig("modeles", "coach"),
          child_model: rec.dig("modeles", "enfant"),
          validator_model: rec.dig("modeles", "juge"),
          teacher_isolation_verified: true,
          deterministic_verdict: "ok",
          ai_review_verdict: rec.dig("verification_ia", "verdict"),
          ai_review_summary: rec.dig("verification_ia", "motif"),
          ai_review_details: rec["verification_ia"] || {},
          final_status: accepted ? "accepted" : "quarantined",
          ready_for_sft: accepted && %w[train validation].include?(rec["split"]),
          outcome_summary: enriched_outcome,
          turns: normalized_turns,
          attempts_count: Array(rec["tours"]).count { |t| t["role"] == "enfant" && t["phase"] == "initial" },
          metadata: {
            "version_tag" => "exp12_v2",
            "scene_id" => rec["scene_id"],
            "split" => rec["split"],
            "profil_code" => rec["profil_code"],
            "profil_nom" => rec["profil_nom"],
            "tool_id" => rec["tool_id"],
            "scene_sha256" => rec["scene_sha256"],
            "ids_appel_locaux" => rec["ids_appel_locaux"]
          }
        )
        dlg.save!
        dialogues_by_tid[rec["id"]] = dlg
        counts[:dialogues_upserted] += 1
        accepted ? counts[:accepted] += 1 : counts[:quarantined] += 1
      end

      manifest_path = @dataset_dir.join("manifest.json")
      if manifest_path.exist?
        manifest = JSON.parse(manifest_path.read(encoding: "UTF-8"))
        examples_by_unit = Hash.new { |h, k| h[k] = { "train" => [], "val" => [] } }

        { "train" => "train.jsonl", "val" => "validation.jsonl" }.each do |split, fn|
          p = @dataset_dir.join(fn)
          next unless p.exist?
          p.read(encoding: "UTF-8").each_line do |line|
            next if line.strip.empty?
            ex = JSON.parse(line)
            unit = ex["unit"] || "M01"
            examples_by_unit[unit][split] << ex
          end
        end

        examples_by_unit.each do |unit_code, splits|
          notion = find_ci_notion!(unit_code)
          ds_code = "CI-V2-#{unit_code}-SFT"
          ds = DatasetVersion.find_or_initialize_by(code: ds_code)
          ds.assign_attributes(
            notion: notion,
            name: "#{unit_code} · Dataset SFT V2 (outils visuels + 5 profils)",
            description: "Jeu SFT V2 assemblé depuis EXP-12 (accepté V4 Pro, langue CI Afrique de l’Ouest).",
            status: "frozen",
            train_count: splits["train"].size,
            val_count: splits["val"].size,
            train_sha256: manifest.dig("sha256", "train.jsonl"),
            val_sha256: manifest.dig("sha256", "validation.jsonl"),
            manifest_path: manifest_path.to_s,
            frozen_at: Time.current,
            source_breakdown: { "exp12_v2" => splits["train"].size + splits["val"].size },
            metadata: { "version_tag" => "exp12_v2", "manifest_version" => manifest["version"] }
          )
          ds.save!
          counts[:datasets_upserted] += 1

          %w[train val].each do |sp|
            splits[sp].each_with_index do |item, idx|
              tid = item["trajectoire_id"]
              dlg = dialogues_by_tid[tid]
              ex_code = item["exemple_id"].presence || "#{ds_code}-#{sp.upcase}-#{idx + 1}"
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
                provenance: item["origin"] == "m01_v4_replay" ? "m01_v4_replay" : "exp12_v2_flash_pro",
                user_prompt: item.dig("messages", 1, "content"),
                target_constat_geste: assistant_raw["constat_geste"],
                target_obstacle: assistant_raw["obstacle"],
                target_outil: assistant_raw["outil_choisi"],
                target_message_enfant: assistant_raw["message_enfant"],
                target_raw: assistant_raw,
                review_status: "verified_v4_pro",
                metadata: { "est_demonstration" => assistant_raw["est_demonstration"], "scene_id" => item["scene_id"] }
              )
              te.save!
              counts[:examples_upserted] += 1
            end
          end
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
