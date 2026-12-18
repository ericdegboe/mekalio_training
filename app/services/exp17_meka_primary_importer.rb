require "json"
require "digest"

class Exp17MekaPrimaryImporter
  EXP17_DIR = Pathname("/Users/ericdegboe/Documents/Projects/Believe/Model_Meka/meka_01/experiences/17_meka_primary_1")
  KB2_DIR = EXP17_DIR.join("konibench_primary/etage2")
  COSTS_PATH = EXP17_DIR.join("per_version_costs_audit.json")

  def initialize(exp17_dir: EXP17_DIR)
    @exp17_dir = Pathname(exp17_dir)
    @costs = read_json!(@exp17_dir.join("per_version_costs_audit.json"))
  end

  def run!
    counts = {
      datasets_upserted: 0,
      examples_upserted: 0,
      training_runs_upserted: 0,
      model_versions_upserted: 0,
      predictions_upserted: 0,
      previous_exps_cost_backfilled: 0
    }

    ApplicationRecord.transaction do
      @m01 = Notion.find_by!(code: "M01")
      @eric = User.find_by(email: "eric@mekalio.org") || User.where(role: "admin").first

      # 1. Datasets scellés MEKA Primary 1.0 -> 2.3-final
      datasets = import_datasets!(counts)

      # 2. Exemples SFT des 2 jeux hybrides phares (V2.1 + V2.3-final)
      import_hybrid_examples!(datasets.fetch("MEKA-P2-1-SFT"), @exp17_dir.join("v2_1/corpus_sealed"), "MP21", counts)
      import_hybrid_examples!(datasets.fetch("MEKA-P2-3-SFT"), @exp17_dir.join("v2_3/corpus_sealed"), "MP23", counts)

      # 3. TrainingRuns complets (11 runs SFT + DPO avec courbes d'époques & coûts exacts)
      runs = import_training_runs!(datasets, counts)

      # 4. Archiver l'ancien champion Phase 1 (EXP-14 JSON 6 clés) avant de promouvoir V2.3
      archive_legacy_champion!

      # 5. ModelVersions (10 versions MEKA Primary 1.0 -> 2.3 ep2.0 & ep1.5) avec motifs & coûts
      models = import_model_versions!(datasets, runs, counts)

      # 6. Prédictions KoniBench Étage 2 v1.1 (170 sondes × 7 modèles MEKA = 1 190 prédictions notées Astra)
      import_konibench_predictions!(models, counts)

      # 7. Rétro-remplissage des coûts exacts sur EXP-11 -> EXP-15 existants
      backfill_previous_exp_costs!(counts)

      # 8. Journaliser l'ImportBatch global (avec bilan financier consolidé)
      record_import_batch!(counts)
    end

    counts
  end

  private

  def read_json!(path)
    JSON.parse(Pathname(path).read(encoding: "UTF-8"))
  end

  def read_json_optional(path)
    p = Pathname(path)
    p.exist? ? JSON.parse(p.read(encoding: "UTF-8")) : {}
  end

  def read_jsonl!(path)
    Pathname(path).read(encoding: "UTF-8").each_line.filter_map do |ln|
      next if ln.strip.empty?
      JSON.parse(ln)
    end
  end

  def file_mtime(path, fallback = Time.current)
    p = Pathname(path)
    p.exist? ? File.mtime(p) : fallback
  end

  def extract_adapter_sha(dir_path)
    p = Pathname(dir_path).join("adapter_model.safetensors")
    p.exist? ? Digest::SHA256.file(p).hexdigest : nil
  end

  def phase_cost(key)
    (@costs[key] || {}).dup
  end

  def parse_eval_log_points(log_path, best_eval_loss)
    p = Pathname(log_path)
    return [] unless p.exist?
    txt = p.read(encoding: "UTF-8", invalid: :replace, undef: :replace)
    pts = []
    last_train_loss = nil

    txt.each_line do |line|
      if (m = line.match(/['"]loss['"]\s*:\s*['"]?([0-9]+(?:\.[0-9]+)?(?:e[+-]?\d+)?)['"]?/i))
        last_train_loss = m[1].to_f.round(5)
      end

      if (m = line.match(/['"]eval_loss['"]\s*:\s*['"]?([0-9]+(?:\.[0-9]+)?(?:e[+-]?\d+)?)['"]?.*?['"]epoch['"]\s*:\s*['"]?([0-9]+(?:\.[0-9]+)?)['"]?/i))
        ev = m[1].to_f.round(5)
        ep = m[2].to_f.round(2)
        pts << {
          "epoch" => ep,
          "step" => nil,
          "train_loss" => last_train_loss,
          "eval_loss" => ev,
          "is_best" => best_eval_loss && (ev - best_eval_loss.to_f).abs < 0.0005
        }
      elsif (m = line.match(/\[EPOCH ([0-9.]+)(?: \| step=(\d+))?\] eval_loss=([0-9.]+)/))
        ep = m[1].to_f.round(2)
        st = m[2] ? m[2].to_i : nil
        ev = m[3].to_f.round(5)
        existing = pts.reverse.find { |pt| (pt["epoch"].to_f - ep).abs < 0.05 }
        if existing
          existing["step"] = st if st
          existing["eval_loss"] = ev
          existing["is_best"] = best_eval_loss && (ev - best_eval_loss.to_f).abs < 0.0002
        else
          pts << {
            "epoch" => ep,
            "step" => st,
            "train_loss" => last_train_loss,
            "eval_loss" => ev,
            "is_best" => best_eval_loss && (ev - best_eval_loss.to_f).abs < 0.0002
          }
        end
      end
    end

    pts
  end

  def extract_trace_eval_points(trace_arr, best_eval_loss)
    arr = Array(trace_arr)
    arr.select { |h| h.is_a?(Hash) && h.key?("eval_loss") }.map do |h|
      ev = h["eval_loss"].to_f.round(5)
      tr = arr.select { |x| x.is_a?(Hash) && x.key?("loss") && x["step"].to_i <= h["step"].to_i }.last
      {
        "epoch" => h["epoch"].to_f.round(2),
        "step" => h["step"].to_i,
        "train_loss" => tr ? tr["loss"].to_f.round(5) : nil,
        "eval_loss" => ev,
        "is_best" => best_eval_loss && (ev - best_eval_loss.to_f).abs < 0.0005
      }
    end
  end

  def import_datasets!(counts)
    specs = [
      {
        code: "MEKA-P1-0-SFT",
        name: "MEKA Primary 1.0 · Dataset SFT Autonome (46 unités CI)",
        manifest: @exp17_dir.join("corpus/sft/3873834f7ed038bc/manifest_train.json"),
        status: "deprecated",
        cost_key: "MP1_0",
        description: "Premier jeu SFT complet MEKA Primary 1.0 (3 350 train / 181 val, texte pur multi-disciplines Maths/Lecture/PC). Remplacé par V1.1 multimodal (Vision) puis l'architecture hybride V2."
      },
      {
        code: "MEKA-P1-0-DPO",
        name: "MEKA Primary 1.0 · Paires DPO On-Policy (168 paires)",
        manifest: @exp17_dir.join("corpus/dpo/meka_p1_dpo_168/manifest_dpo.json"),
        status: "deprecated",
        cost_key: "MP1_0",
        description: "150 paires train / 18 val on-policy générées à partir du checkpoint SFT 1.0 (texte + outils, 0 % fuite MekaBench). A porté MEKA 1.0 DPO à 62,9 % Test Chat."
      },
      {
        code: "MEKA-P1-1-SFT",
        name: "MEKA Primary 1.1 · Dataset SFT Multimodal (Vision + Hybrid Thinking)",
        manifest: @exp17_dir.join("v1_1/corpus_sealed/manifest_train_v11.json"),
        status: "frozen",
        cost_key: "MP1_1",
        description: "4 441 train / 261 val : 3 350 replay V1.0 + 605 texte ciblé + 486 exemples Vision (243 photos cahiers Seyès & Nano Banana en double mode think=off/on). Base du champion autonome V1.1 et du replay Vision V2.x."
      },
      {
        code: "MEKA-P1-1-DPO",
        name: "MEKA Primary 1.1 · Paires DPO Multimodales (168 paires)",
        manifest: @exp17_dir.join("v1_1/dpo/corpus_dpo_v11/manifest_dpo_v11.json"),
        status: "frozen",
        cost_key: "MP1_1",
        description: "150 paires train / 18 val strictes on-policy (90 think=on, 78 think=off, anti-raccourci 100 %, 228 tenseurs Vision préservés bit-à-bit)."
      },
      {
        code: "MEKA-P1-2-SFT",
        name: "MEKA Primary 1.2 · Dataset SFT Deep-Think Synthétique (192 mots)",
        manifest: @exp17_dir.join("v1_2/corpus_sealed/manifest_train_v12.json"),
        status: "deprecated",
        cost_key: "MP1_2",
        description: "4 809 train / 296 val (588 Vision, 1 390 exemples think=on à médiane 192 mots). Déprécié après évaluation : les ~270k mots de pensée synthétique ont saturé la capacité du LoRA r=32 et dégradé think=off."
      },
      {
        code: "MEKA-P1-2-DPO",
        name: "MEKA Primary 1.2 · Paires DPO Deep-Think (198 paires)",
        manifest: @exp17_dir.join("v1_2/dpo/corpus_dpo_v12/manifest_dpo_v12.json"),
        status: "deprecated",
        cost_key: "MP1_2",
        description: "176 train / 22 val (dont 94 paires cat3_changement). Déprécié : la sur-représentation cat3 (47,5 %) a fait sauter la mention explicite d'erreur (+25 rejets sans drapeau à 3/5)."
      },
      {
        code: "MEKA-P2-0-SFT",
        name: "MEKA Primary 2.0 · Premier Dataset SFT Hybride D1+ & Invariants",
        manifest: @exp17_dir.join("v2/corpus_sealed/manifest_train_v2.json"),
        status: "deprecated",
        cost_key: "MP2_0",
        description: "2 657 train / 120 val (1 317 hybrides [APP] + 1 340 replay V1.1, 231 Vision, 455 outils, enable_thinking=False). Premier corpus du contrat hybride + transmission d'invariants. Remplacé par V2.1 100 % audité."
      },
      {
        code: "MEKA-P2-0-DPO",
        name: "MEKA Primary 2.0 · Micro-DPO Hybride (196 paires)",
        manifest: nil,
        train_count: 176,
        val_count: 20,
        frozen_at: file_mtime(@exp17_dir.join("resultats_gpu/meka-p2-v2-ca6301c2/dpo_v2/entrainement_dpo_v2.json")),
        status: "deprecated",
        cost_key: "MP2_0",
        description: "176 train / 20 val (151 plain_text + 25 tools_step1). Déprécié après que V2.0 DPO ait perdu -5,9 pts sur KoniBench (49,4 % vs 55,3 % SFT) : décision d'abandonner la DPO en régime hybride."
      },
      {
        code: "MEKA-P2-1-SFT",
        name: "MEKA Primary 2.1 · Dataset SFT Hybride 100 % Audité (Strict-Grounding)",
        manifest: @exp17_dir.join("v2_1/corpus_sealed/manifest_train_v2.json"),
        status: "frozen",
        cost_key: "MP2_1",
        description: "1 922 train / 101 val (1 594 hybrides 100 % relus + 328 replay propre dont 116 Vision, 225 outils, 0 % fuite KoniBench). A produit MEKA 2.1 (67,1 % KoniBench #3 ex æquo, 95,8 % Bloc C)."
      },
      {
        code: "MEKA-P2-2-SFT",
        name: "MEKA Primary 2.2 · Dataset SFT Hybride Anti-Pattern (Zéro Tic)",
        manifest: @exp17_dir.join("v2_2/corpus_sealed/manifest_train_v2.json"),
        status: "deprecated",
        cost_key: "MP2_2",
        description: "1 889 train / 103 val (1 561 hybrides + 328 replay dont 116 Vision). Déprécié après évaluation : l'élimination agressive des amorces et le raccourcissement ont fait chuter S3 (14 %) et Bloc C (62,5 %), malgré Bloc B 76,7 %."
      },
      {
        code: "MEKA-P2-3-SFT",
        name: "MEKA Primary 2.3-final · Dataset SFT Chirurgical (Validé Astra 3 passes)",
        manifest: @exp17_dir.join("v2_3/corpus_sealed/manifest_train_v2.json"),
        status: "frozen",
        cost_key: "MP2_3",
        description: "2 072 train / 109 val (1 744 hybrides + 328 replay dont 116 Vision, 46/46 unités, 0 doublon, 0 troncature à 4 096 tok, 530 sous-étapes 3 clés uniformes, 7 paires forkées T1 identique, 5 178 solutions synchronisées, 78+14 correctifs audités). Feu vert indépendant Astra."
      }
    ]

    result = {}
    specs.each do |sp|
      man = sp[:manifest]&.exist? ? read_json!(sp[:manifest]) : {}
      files = man["files"] || {}
      tr_file = files["train_v2.jsonl"] || files["train.jsonl"] || files["train_dpo.jsonl"] || {}
      va_file = files["validation_v2.jsonl"] || files["validation.jsonl"] || files["val_dpo.jsonl"] || files["validation_dpo.jsonl"] || {}

      tr_cnt = sp[:train_count] || man.dig("counts", "train_total") || man["train_total"] || man["train_pairs"] || 0
      va_cnt = sp[:val_count] || man.dig("counts", "validation_total") || man["val_total"] || man["val_pairs"] || 0
      frozen_str = man["sealed_utc"] || man["generated_at"]
      frozen_at = sp[:frozen_at] || (frozen_str ? (Time.zone.parse(frozen_str.to_s) rescue nil) : nil) || (sp[:manifest] ? file_mtime(sp[:manifest]) : Time.current)

      cost = phase_cost(sp[:cost_key])
      breakdown = (man["train_stats"] || man["origins_train"] || man["by_cat"] || man["train_disciplines"] || {}).dup
      breakdown["train_total"] = tr_cnt
      breakdown["validation_total"] = va_cnt

      ds = DatasetVersion.find_or_initialize_by(code: sp[:code])
      ds.assign_attributes(
        notion: @m01,
        name: sp[:name],
        description: sp[:description],
        status: sp[:status],
        train_count: tr_cnt.to_i,
        val_count: va_cnt.to_i,
        train_sha256: tr_file["sha256"],
        val_sha256: va_file["sha256"],
        source_breakdown: breakdown,
        manifest_path: sp[:manifest]&.to_s,
        frozen_at: frozen_at,
        metadata: {
          "version_tag" => sp[:code].downcase,
          "corpus_version" => man["version"],
          "enable_thinking" => man.key?("enable_thinking") ? man["enable_thinking"] : nil,
          "manifest_sha256" => (sp[:manifest]&.exist? ? Digest::SHA256.file(sp[:manifest]).hexdigest : nil),
          "provenance_note" => man["provenance_note"],
          "cost_breakdown" => cost
        }.compact
      )
      ds.save!
      result[sp[:code]] = ds
      counts[:datasets_upserted] += 1
    end
    result
  end

  def import_hybrid_examples!(ds, corpus_dir, prefix, counts)
    existing = TrainingExample.where(dataset_version_id: ds.id).index_by(&:code)
    now = Time.current
    to_insert = []

    { "train" => "train_v2.jsonl", "val" => "validation_v2.jsonl" }.each do |sp, fn|
      path = corpus_dir.join(fn)
      next unless path.exist?
      read_jsonl!(path).each_with_index do |item, idx|
        ex_code = item["id"].presence || "#{prefix}-#{sp.upcase}-#{idx + 1}"
        msgs = Array(item["messages"])
        first_user = msgs.find { |m| m["role"] == "user" }&.dig("content").to_s
        last_asst = msgs.reverse.find { |m| m["role"] == "assistant" && m["content"].to_s.strip.present? }
        tools_used = msgs.flat_map { |m| Array(m["tool_calls"]).map { |tc| tc.dig("function", "name") } }.compact.uniq
        origin = item["origin"].to_s.presence || "v2_hybrid"
        unit = item["unit"].to_s.presence || item["competence"].to_s.presence || (first_user[/"competence"\s*:\s*"([^"]+)"/, 1]) || "CI"
        statut = first_user[/"statut"\s*:\s*"([^"]+)"/, 1]
        politique = first_user[/"politique_tour"\s*:\s*"([^"]+)"/, 1]
        methode = first_user[/"methode_cle"\s*:\s*"([^"]+)"/, 1]

        attrs = {
          dataset_version_id: ds.id,
          code: ex_code,
          split: sp,
          sub_notion: unit,
          family: item["discipline"] || item["scenario"],
          coach_role: politique || (item["image_relpath"].present? ? "VISION" : "HYBRIDE"),
          phase: item["scenario"] || "multi_tours",
          provenance: origin,
          user_prompt: first_user.truncate(2000),
          target_constat_geste: methode.presence || "Turns=#{msgs.count { |m| m['role'] == 'assistant' }} · #{origin}",
          target_obstacle: statut,
          target_outil: tools_used.any? ? tools_used.join(", ") : (item["image_relpath"].present? ? "vision_photo" : "parole_seule"),
          target_message_enfant: (last_asst&.dig("content") || "").to_s.truncate(1200),
          target_action_attendue: item["source_fiche_id"] || item["fiche_id"],
          target_raw: {
            "turns_count" => msgs.size,
            "assistant_turns" => msgs.count { |m| m["role"] == "assistant" },
            "has_image" => item["image_relpath"].present?,
            "image_relpath" => item["image_relpath"],
            "tools_used" => tools_used
          },
          review_status: "audited_100pct",
          metadata: {
            "unit" => unit,
            "origin" => origin,
            "scenario" => item["scenario"],
            "has_image" => item["image_relpath"].present?
          }.compact,
          created_at: now,
          updated_at: now
        }

        if existing[ex_code]
          existing[ex_code].update!(attrs.except(:created_at))
        else
          to_insert << attrs
        end
        counts[:examples_upserted] += 1
      end
    end

    to_insert.each_slice(500) { |slice| TrainingExample.insert_all!(slice) } if to_insert.any?
  end

  def import_training_runs!(datasets, counts)
    rg = @exp17_dir.join("resultats_gpu")

    run_defs = [
      {
        code: "MP1-0-SFT-R32-E4B",
        group: "MEKA-P1.0",
        title: "MEKA Primary 1.0 · SFT Texte Autonome (Gemma 4 E4B LoRA r=32)",
        ds_code: "MEKA-P1-0-SFT",
        ent_path: rg.join("meka-p1-sft-6726a1ea/entrainement.json"),
        ckpt_dir: rg.join("meka-p1-sft-6726a1ea/best_checkpoint"),
        artifact: rg.join("meka-p1-sft-6726a1ea/adaptateur_meka_primary_1_sft.zip"),
        gpu: "NVIDIA L4 (Colab)",
        cost_key: "MP1_0",
        notes: "Session meka-p1-sft-6726a1ea. 3 350 train / 181 val, enable_thinking=off. Meilleur checkpoint époque 2 (eval_loss=0,81770). Premier modèle MEKA Primary (59,6 % MekaBench Test)."
      },
      {
        code: "MP1-0-DPO-E4B",
        group: "MEKA-P1.0",
        title: "MEKA Primary 1.0 · DPO On-Policy (150 paires)",
        ds_code: "MEKA-P1-0-DPO",
        ent_path: rg.join("meka-p1-dpo-48f411b9/entrainement_dpo.json"),
        ckpt_dir: rg.join("meka-p1-dpo-48f411b9"),
        artifact: rg.join("meka-p1-dpo-48f411b9/adaptateur_meka_primary_1_dpo.zip"),
        gpu: "NVIDIA L4 (Colab)",
        cost_key: "MP1_0",
        notes: "Session meka-p1-dpo-48f411b9 (beta=0,1, sft_anchor=0,25, lr=5e-6). A porté MEKA 1.0 à 62,9 % Test Chat (off) / 64,3 % Global (think), mais Photos plafonné à 45 % sans Vision LoRA."
      },
      {
        code: "MP1-1-SFT-MULTIMODAL-E4B",
        group: "MEKA-P1.1",
        title: "MEKA Primary 1.1 · SFT Multimodal Vision + Hybrid Thinking",
        ds_code: "MEKA-P1-1-SFT",
        ent_path: rg.join("meka-p11-sft-5e1ca9db/entrainement.json"),
        ckpt_dir: rg.join("meka-p11-sft-5e1ca9db/best_checkpoint"),
        artifact: rg.join("meka-p11-sft-5e1ca9db/adaptateur_meka_primary_11_sft.zip"),
        gpu: "NVIDIA L4 (Colab)",
        cost_key: "MP1_1",
        notes: "Session meka-p11-sft-5e1ca9db (93 min sur L4, VRAM max 16,61 Go). finetune_vision_layers=True (228 clés Vision LoRA). 4 441 train (486 Vision) / 261 val. Best eval_loss=0,82028."
      },
      {
        code: "MP1-1-DPO-E4B",
        group: "MEKA-P1.1",
        title: "MEKA Primary 1.1 · DPO Multimodale (228 clés Vision préservées)",
        ds_code: "MEKA-P1-1-DPO",
        ent_path: rg.join("meka-p11-dpo-d8115649/entrainement_dpo.json"),
        ckpt_dir: rg.join("meka-p11-dpo-d8115649/best_dpo_checkpoint"),
        artifact: rg.join("meka-p11-dpo-d8115649/best_dpo_v11.zip"),
        gpu: "NVIDIA L4 (Colab)",
        cost_key: "MP1_1",
        notes: "Session meka-p11-dpo-d8115649 (19m33s). 150 paires train / 18 val, max_vis_delta=0,0 (Vision 100 % préservée). Exporté en GGUF Q4_K_M + mmproj-F16 sous `meka-primary1`. Champion autonome V1 (Photos 55 %, Cat 5 90,6 % req_ok)."
      },
      {
        code: "MP1-2-SFT-DEEPTHINK-E4B",
        group: "MEKA-P1.2",
        title: "MEKA Primary 1.2 · SFT Multimodal Deep-Think Synthétique (192 mots)",
        ds_code: "MEKA-P1-2-SFT",
        ent_path: rg.join("meka-p12-sft-979abde4/entrainement.json"),
        ckpt_dir: rg.join("meka-p12-sft-979abde4/best_checkpoint"),
        artifact: rg.join("meka-p12-sft-979abde4/adaptateur_meka_primary_12_sft.zip"),
        gpu: "NVIDIA L4 (Colab)",
        cost_key: "MP1_2",
        notes: "Session meka-p12-sft-979abde4 (128 min sur L4, VRAM max 16,66 Go). 4 809 train / 296 val, best eval_loss=0,84439 (ép 2). Les ~270k mots de pensée synthétique ont saturé le LoRA r=32."
      },
      {
        code: "MP1-2-DPO-E4B",
        group: "MEKA-P1.2",
        title: "MEKA Primary 1.2 · DPO Deep-Think (176 paires)",
        ds_code: "MEKA-P1-2-DPO",
        ent_path: rg.join("meka-p12-dpo-aa3cf9dc/entrainement_dpo.json"),
        ckpt_dir: rg.join("meka-p12-dpo-aa3cf9dc/best_dpo_checkpoint"),
        artifact: rg.join("meka-p12-dpo-aa3cf9dc/best_dpo_v11.zip"),
        gpu: "NVIDIA L4 (Colab)",
        cost_key: "MP1_2",
        notes: "Session meka-p12-dpo-aa3cf9dc (24 min). Drapeaux graves réduits (-23 % exactitude), mais +25 rejets sans drapeau à 3/5 en Cat 3 → modèle rejeté."
      },
      {
        code: "MP2-0-SFT-HYBRIDE-E4B",
        group: "MEKA-P2.0",
        title: "MEKA Primary 2.0 · SFT Multimodal Hybride D1+ & Invariants",
        ds_code: "MEKA-P2-0-SFT",
        ent_path: rg.join("meka-p2-v2-ca6301c2/sft_v2/entrainement.json"),
        log_path: rg.join("meka-p2-v2-ca6301c2/entrainement_sft_v2.log"),
        ckpt_dir: rg.join("meka-p2-v2-ca6301c2/sft_v2/best_checkpoint"),
        artifact: rg.join("meka-p2-v2-ca6301c2/sft_v2/adaptateur_meka_primary_v2_sft.zip"),
        gpu: "NVIDIA L4 (Colab)",
        cost_key: "MP2_0",
        notes: "Session meka-p2-v2-ca6301c2 (189 min sur L4, max_seq=3328, trunc=0). Pivot architecture hybride [APP] + transmission d'invariants + outils dynamiques Mode A. KoniBench v1.1 : 55,3 % (94/170)."
      },
      {
        code: "MP2-0-DPO-HYBRIDE-E4B",
        group: "MEKA-P2.0",
        title: "MEKA Primary 2.0 · Micro-DPO Hybride (176 paires)",
        ds_code: "MEKA-P2-0-DPO",
        ent_path: rg.join("meka-p2-v2-ca6301c2/dpo_v2/entrainement_dpo_v2.json"),
        log_path: rg.join("meka-p2-v2-ca6301c2/entrainement_dpo_v2.log"),
        ckpt_dir: rg.join("meka-p2-v2-ca6301c2/dpo_v2/best_dpo_v2_checkpoint"),
        artifact: rg.join("meka-p2-v2-ca6301c2/dpo_v2/adaptateur_meka_primary_v2_dpo.zip"),
        gpu: "NVIDIA L4 (Colab)",
        cost_key: "MP2_0",
        notes: "Session meka-p2-v2-ca6301c2 (DPO). Rejeté : baisse -5,9 pts sur KoniBench (49,4 % vs 55,3 % SFT) et +8 erreurs exactitude → abandon définitif de la DPO pour V2.1–V2.3."
      },
      {
        code: "MP2-1-SFT-HYBRIDE-E4B",
        group: "MEKA-P2.1",
        title: "MEKA Primary 2.1 · SFT Multimodal Hybride 100 % Audité (Sans DPO)",
        ds_code: "MEKA-P2-1-SFT",
        ent_path: rg.join("meka-p21-8a3dfa31/sft_v2_1/entrainement.json"),
        log_path: rg.join("meka-p21-8a3dfa31/entrainement_sft_v2_1.log"),
        ckpt_dir: rg.join("meka-p21-8a3dfa31/sft_v2_1/best_checkpoint"),
        artifact: rg.join("meka-p21-8a3dfa31/sft_v2_1/adaptateur_meka_primary_v2_1_sft.zip"),
        gpu: "NVIDIA L4 (Colab)",
        cost_key: "MP2_1",
        notes: "Session meka-p21-8a3dfa31 (171 min sur L4, VRAM max 16,72 Go, trunc=0). Best eval_loss=0,83959 (ép 2, checkpoint-242). Bond majeur +18,3 pts sur KoniBench v1.1 (67,1 %, 114/170, #3 ex æquo avec Gemini 3.5 Flash & Mistral Medium 3.5)."
      },
      {
        code: "MP2-2-SFT-HYBRIDE-E4B",
        group: "MEKA-P2.2",
        title: "MEKA Primary 2.2 · SFT Multimodal Hybride Anti-Pattern (Sans DPO)",
        ds_code: "MEKA-P2-2-SFT",
        ent_path: rg.join("meka-p22-sft-a117904d/sft_v2_2/entrainement.json"),
        log_path: rg.join("meka-p22-sft-a117904d/entrainement_sft_v2_2.log"),
        ckpt_dir: rg.join("meka-p22-sft-a117904d/sft_v2_2/best_checkpoint"),
        artifact: rg.join("meka-p22-sft-a117904d/sft_v2_2/adaptateur_meka_primary_v2_2_sft.zip"),
        gpu: "NVIDIA L4 (Colab)",
        cost_key: "MP2_2",
        notes: "Session meka-p22-sft-a117904d (172 min sur L4, VRAM max 16,76 Go, export CPU High-RAM 0,14 CU). Best eval_loss=0,85368 (ép 2). Rejeté : baisse -10,6 pts KoniBench (56,5 %), S3 chuté à 14 % malgré gain Bloc B (76,7 %) et naturalité (1,55/2)."
      },
      {
        code: "MP2-3-SFT-HYBRIDE-E4B",
        group: "MEKA-P2.3",
        title: "MEKA Primary 2.3-final · SFT Multimodal Chirurgical (4 096 tok, mi-époque)",
        ds_code: "MEKA-P2-3-SFT",
        ent_path: rg.join("meka-p23-sft-f2d23173/sft_v2_3/entrainement.json"),
        trainer_state_path: rg.join("meka-p23-sft-f2d23173/sft_v2_3/checkpoints_intermediaires/checkpoint-390/trainer_state.json"),
        log_path: rg.join("meka-p23-sft-f2d23173/entrainement_sft_v2_3.log"),
        ckpt_dir: rg.join("meka-p23-sft-f2d23173/sft_v2_3/best_checkpoint"),
        artifact: rg.join("meka-p23-sft-f2d23173/sft_v2_3/best_checkpoint"),
        gpu: "NVIDIA L4 (Colab)",
        cost_key: "MP2_3",
        notes: "Session meka-p23-sft-f2d23173 (188 min training / 3h28 total sur L4, VRAM max 16,69 Go, trunc_cnt=0, vis_trunc_cnt=0, max_seq=3 458 / 4 096). 6 sauvegardes mi-époque rapatriées (0 échec). Best eval_loss=0,85055 à l'époque 2,0 (checkpoint-260) ; checkpoint-195 (ép 1,5, eval_loss=0,86713) également exporté et comparé sur KoniBench."
      }
    ]

    result = {}
    run_defs.each do |rd|
      ent = read_json_optional(rd[:ent_path])
      met = ent["metriques"] || {}
      hyp = (ent["hyperparametres"] || {}).dup
      if hyp.empty?
        %w[r alpha lr beta rpo_alpha sft_anchor epochs epochs_max batch_effectif max_seq_length load_in_4bit].each do |k|
          hyp[k] = ent[k] if ent.key?(k)
        end
      end
      hyp["enable_thinking"] = ent["enable_thinking"] if ent.key?("enable_thinking")
      hyp["finetune_vision_layers"] = ent["finetune_vision_layers"] if ent.key?("finetune_vision_layers")
      hyp["cost_breakdown"] = phase_cost(rd[:cost_key])

      best_ev = met["best_eval_loss"] || ent["best_eval_loss"] || ent["meilleure_loss_validation"]
      tr_loss = met["train_loss"] || ent["train_loss"] || ent["loss_entrainement"]
      dur_s = (met["duree_s"] || ent["duree_s"]).to_f.round
      best_ckpt_raw = met["best_checkpoint"] || met["best_checkpoint_step"] || ent["best_checkpoint"] || ent["meilleur_checkpoint"]
      best_ckpt = best_ckpt_raw ? File.basename(best_ckpt_raw.to_s) : nil

      # Courbes par époque (priorité aux traces complètes contenant train_loss + eval_loss)
      ts_json = rd[:trainer_state_path]&.exist? ? read_json_optional(rd[:trainer_state_path]) : {}
      epoch_metrics = if ts_json["log_history"].is_a?(Array) && ts_json["log_history"].any?
                        extract_trace_eval_points(ts_json["log_history"], best_ev)
                      elsif ent["historique"].is_a?(Array)
                        extract_trace_eval_points(ent["historique"], best_ev)
                      elsif ent["trace"].is_a?(Array)
                        extract_trace_eval_points(ent["trace"], best_ev)
                      elsif rd[:log_path]&.exist?
                        parse_eval_log_points(rd[:log_path], best_ev)
                      elsif met["eval_history"].is_a?(Array) && met["eval_history"].any?
                        met["eval_history"].map do |pt|
                          ev = pt["eval_loss"].to_f.round(5)
                          {
                            "epoch" => pt["epoch"].to_f.round(2),
                            "step" => pt["step"].to_i,
                            "eval_loss" => ev,
                            "is_best" => best_ev && (ev - best_ev.to_f).abs < 0.0002
                          }
                        end
                      else
                        []
                      end

      best_pt = epoch_metrics.find { |x| x["is_best"] }
      best_epoch = (best_pt ? best_pt["epoch"].to_f.round : (ent["meilleure_epoque"]&.to_f&.round || 2))
      epochs_done = epoch_metrics.any? ? epoch_metrics.map { |x| x["epoch"].to_f }.max.round : (hyp["epochs_max"] || hyp["epochs"] || 3).to_i

      completed_at = file_mtime(rd[:ent_path])
      started_at = dur_s.positive? ? (completed_at - dur_s.seconds) : completed_at
      adapter_sha = ent["best_dpo_sha256"] || extract_adapter_sha(rd[:ckpt_dir])

      tr = TrainingRun.find_or_initialize_by(code: rd[:code])
      tr.assign_attributes(
        notion: @m01,
        dataset_version: datasets[rd[:ds_code]],
        experiment_group: rd[:group],
        title: rd[:title],
        base_model: ent["modele_base"] || ent["model"] || "unsloth/gemma-4-E4B-it",
        quantization: "4-bit NF4 (Unsloth) → GGUF Q4_K_M + mmproj-F16",
        gpu_type: rd[:gpu],
        status: "completed",
        epochs_completed: epochs_done,
        best_epoch: best_epoch,
        best_checkpoint: best_ckpt,
        final_train_loss: tr_loss ? tr_loss.to_f.round(5) : nil,
        best_eval_loss: best_ev ? best_ev.to_f.round(5) : nil,
        duration_seconds: dur_s.positive? ? dur_s : nil,
        stop_reason: "#{epochs_done} époques · meilleur #{best_ckpt || "ep #{best_epoch}"} (eval_loss=#{best_ev ? format('%.5f', best_ev.to_f) : '—'})",
        reload_verified: true,
        hyperparameters: hyp,
        epoch_metrics: epoch_metrics,
        adapter_sha256: adapter_sha,
        artifact_location: rd[:artifact].to_s,
        guardrail_version: rd[:group].downcase.tr(".", "_"),
        notes: rd[:notes],
        started_at: started_at,
        completed_at: completed_at
      )
      tr.save!
      result[rd[:code]] = tr
      counts[:training_runs_upserted] += 1
    end
    result
  end

  def archive_legacy_champion!
    legacy = ModelVersion.find_by(code: "EXP14-CI-V4-PROPRE-E4B")
    return unless legacy && legacy.status == "champion"
    legacy.update!(
      status: "archived",
      decision_by: @eric,
      decision_made_at: Time.current,
      decision_rationale: "#{legacy.decision_rationale} [Archivé en tant qu'ancien champion Phase 1 JSON 6 clés après passage à l'architecture hybride MEKA Primary V2.x.]"
    )
  end

  def load_kb_summary(tag)
    p = KB2_DIR.join("runs", tag, "notations_170_astra63_high.jsonl")
    return nil unless p.exist?
    rows = read_jsonl!(p)
    n = rows.size
    acc = rows.count { |r| r["verdict"] == "ACCEPTE" }
    mean5 = n.positive? ? (rows.sum { |r| r["note_5"].to_f } / n).round(2) : 0.0
    by_bloc = rows.group_by { |r| r["bloc"] }.transform_values do |arr|
      a = arr.count { |x| x["verdict"] == "ACCEPTE" }
      { "acc" => a, "n" => arr.size, "pct" => (100.0 * a / arr.size).round(1), "mean5" => (arr.sum { |x| x["note_5"].to_f } / arr.size).round(2) }
    end
    by_disc = rows.group_by { |r| r["discipline"] }.transform_values do |arr|
      a = arr.count { |x| x["verdict"] == "ACCEPTE" }
      { "acc" => a, "n" => arr.size, "pct" => (100.0 * a / arr.size).round(1), "mean5" => (arr.sum { |x| x["note_5"].to_f } / arr.size).round(2) }
    end
    crits = {}
    %w[exactitude_factuelle non_divulgation guidage_et_adaptation transmission_invariant suivi_etapes_et_emotions naturalite_et_concision].each do |ck|
      vs = rows.filter_map { |r| v = r.dig("scores", ck); v.is_a?(Integer) ? v : nil }
      next if vs.empty?
      crits[ck] = (vs.sum.to_f / vs.size).round(2)
    end
    {
      "tag" => tag,
      "n" => n,
      "accepted" => acc,
      "accepte_pct" => (100.0 * acc / n).round(1),
      "note_moyenne_5" => mean5,
      "by_bloc" => by_bloc,
      "by_discipline" => by_disc,
      "subscores_2" => crits
    }
  end

  def import_model_versions!(datasets, runs, counts)
    sw21 = read_json_optional(@exp17_dir.join("v2_3/sweep_500_clean/audit_qualitatif_500_clean_meka_primary2_1_summary.json"))
    sw22 = read_json_optional(@exp17_dir.join("v2_3/sweep_500_clean/audit_qualitatif_500_clean_meka_primary2_2_summary.json"))
    sw23 = read_json_optional(@exp17_dir.join("v2_3/sweep_500_clean/audit_qualitatif_500_clean_meka_primary2_3_summary.json"))

    kb_p11 = load_kb_summary("v1_1_meka_primary1")
    kb_p20_sft = load_kb_summary("v1_1_meka_primary2_sft")
    kb_p20_dpo = load_kb_summary("v1_1_meka_primary2_dpo")
    kb_p21 = load_kb_summary("v1_1_meka_primary2_1_sft")
    kb_p22 = load_kb_summary("v1_1_meka_primary2_2_sft")
    kb_p23 = load_kb_summary("meka_primary2_3_v1_1")
    kb_p23_15 = load_kb_summary("meka_primary2_3_ep15_v1_1")

    defs = [
      {
        code: "MEKA-PRIMARY-1-0-SFT",
        name: "MEKA Primary 1.0 · SFT Texte Autonome",
        run_code: "MP1-0-SFT-R32-E4B",
        ds_code: "MEKA-P1-0-SFT",
        status: "archived",
        pass_rate: 59.6, passed: 143, total: 240, pairs_ok: 12, pairs_tot: 40, geste: 73.8, elo: 1280,
        protocol: "MekaBench-Primary v1.0 (240 Test, Chat Excel)",
        cost_key: "MP1_0",
        rationale: "Archivé : premier modèle MEKA Primary autonome sur les 46 unités CI (59,6 % Test, +31,3 pts vs Gemma 4 E4B base 28,3 %). Dépassé par DPO 1.0 (62,9 %) puis V1.1 multimodal.",
        extra: { "mekabench_v1" => { "test_240_pct" => 59.6, "s100" => 73.8, "photos_40_pct" => 30.0, "cat5_test_pct" => 68.8 } }
      },
      {
        code: "MEKA-PRIMARY-1-0-DPO",
        name: "MEKA Primary 1.0 · SFT + DPO On-Policy",
        run_code: "MP1-0-DPO-E4B",
        ds_code: "MEKA-P1-0-DPO",
        status: "archived",
        pass_rate: 62.9, passed: 151, total: 240, pairs_ok: 16, pairs_tot: 40, geste: 76.1, elo: 1300,
        protocol: "MekaBench-Primary v1.0 (240 Test, Chat Excel)",
        cost_key: "MP1_0",
        rationale: "Archivé : gain +3,3 pts vs SFT 1.0 (62,9 % off / 64,3 % global think, S100=80,2), mais Vision plafonnée à 45 % faute de fine-tuning des couches Vision. Remplacé par V1.1 multimodal.",
        extra: { "mekabench_v1" => { "test_240_off_pct" => 62.9, "global_300_think_pct" => 64.3, "s100_think" => 80.2, "photos_40_pct" => 45.0 } }
      },
      {
        code: "MEKA-PRIMARY-1-1",
        name: "MEKA Primary 1.1 · Multimodal Vision + Hybrid Thinking (meka-primary1)",
        run_code: "MP1-1-DPO-E4B",
        ds_code: "MEKA-P1-1-SFT",
        status: "archived",
        pass_rate: kb_p11["accepte_pct"], passed: kb_p11["accepted"], total: kb_p11["n"],
        pairs_ok: 13, pairs_tot: 40, geste: (kb_p11["note_moyenne_5"] * 20).round(1), elo: 1320,
        protocol: "KoniBench Étage 2 v1.1 (170 OOD, Astra high) · ex-Champion autonome MekaBench 60,4 % API / 55 % Photos",
        cost_key: "MP1_1",
        rationale: "Archivé (ex-Champion autonome V1) : record Vision autonome (55 % Photos +10 pts, Δ_vis divisé par 2) et Cat 5 (90,6 % req_ok devant Sonnet 5.5). Sur le nouveau contrat hybride KoniBench Étage 2 v1.1, plafonne à 48,8 % (83/170, S3 6 %, transmission 1,29/2) → remplacé par la lignée hybride V2.",
        extra: {
          "ollama_model" => "meka-primary1",
          "mekabench_v1" => { "test_240_api_off_pct" => 60.4, "test_240_chat_off_pct" => 64.6, "photos_40_on_pct" => 55.0, "cat5_req_ok_pct" => 90.6 },
          "konibench_v1_1" => kb_p11
        }
      },
      {
        code: "MEKA-PRIMARY-1-2",
        name: "MEKA Primary 1.2 · Deep-Think Synthétique (192 mots)",
        run_code: "MP1-2-DPO-E4B",
        ds_code: "MEKA-P1-2-SFT",
        status: "rejected",
        pass_rate: 56.2, passed: 135, total: 240, pairs_ok: nil, pairs_tot: nil, geste: 72.8, elo: 1240,
        protocol: "MekaBench-Primary v1.0 (240 Test, API Opus 5.5 strict)",
        cost_key: "MP1_2",
        rationale: "Rejeté : malgré -23 % de défauts d'exactitude (70→54) et Oracle +8 pts (74 %), le score Test recule (53,8 % on / 56,2 % off vs 60,4 % V1.1). Deux causes identifiées : (1) ~270k mots de pensée synthétique ont saturé le LoRA r=32 ; (2) la DPO 1.2 (47,5 % cat3) a fait exploser les rejets sans drapeau à 3/5 (20→45) en sautant la mention explicite de l'erreur.",
        extra: { "mekabench_v1" => { "test_240_off_pct" => 56.2, "test_240_on_pct" => 53.8, "dev_60_on_pct" => 73.3, "oracle_50_on_pct" => 74.0 } }
      },
      {
        code: "MEKA-PRIMARY-2-0-SFT",
        name: "MEKA Primary 2.0 · SFT Hybride D1+ (meka-primary2-sft)",
        run_code: "MP2-0-SFT-HYBRIDE-E4B",
        ds_code: "MEKA-P2-0-SFT",
        status: "archived",
        pass_rate: kb_p20_sft["accepte_pct"], passed: kb_p20_sft["accepted"], total: kb_p20_sft["n"],
        pairs_ok: nil, pairs_tot: nil, geste: (kb_p20_sft["note_moyenne_5"] * 20).round(1), elo: 1350,
        protocol: "KoniBench Étage 2 v1.1 (170 OOD, Astra high)",
        cost_key: "MP2_0",
        rationale: "Archivé : premier modèle entraîné sur le contrat hybride [APP] + transmission d'invariants (55,3 %, +6,5 pts vs V1.1, transmission 1,76/2 vs 1,29/2). Dépassé par V2.1 (+11,8 pts) après audit 100 % du corpus.",
        extra: { "ollama_model" => "meka-primary2-sft", "konibench_v1_1" => kb_p20_sft }
      },
      {
        code: "MEKA-PRIMARY-2-0-DPO",
        name: "MEKA Primary 2.0 · Micro-DPO Hybride (meka-primary2-dpo)",
        run_code: "MP2-0-DPO-HYBRIDE-E4B",
        ds_code: "MEKA-P2-0-DPO",
        status: "rejected",
        pass_rate: kb_p20_dpo["accepte_pct"], passed: kb_p20_dpo["accepted"], total: kb_p20_dpo["n"],
        pairs_ok: nil, pairs_tot: nil, geste: (kb_p20_dpo["note_moyenne_5"] * 20).round(1), elo: 1310,
        protocol: "KoniBench Étage 2 v1.1 (170 OOD, Astra high)",
        cost_key: "MP2_0",
        rationale: "Rejeté : régression nette de -5,9 pts face à V2.0 SFT (49,4 % vs 55,3 % ; Exact.=0 aggravé de 49→57 ; Bloc C chuté de 66,7 %→50,0 %). Décision actée : supprimer la DPO en régime hybride (SFT pur sur données 100 % propres dès V2.1).",
        extra: { "ollama_model" => "meka-primary2-dpo", "konibench_v1_1" => kb_p20_dpo }
      },
      {
        code: "MEKA-PRIMARY-2-1",
        name: "MEKA Primary 2.1 · Hybride 100 % Audité (meka-primary2-1 · Co-finaliste)",
        run_code: "MP2-1-SFT-HYBRIDE-E4B",
        ds_code: "MEKA-P2-1-SFT",
        status: "in_review",
        pass_rate: kb_p21["accepte_pct"], passed: kb_p21["accepted"], total: kb_p21["n"],
        pairs_ok: sw21["full_s3_ok"], pairs_tot: 500, geste: (kb_p21["note_moyenne_5"] * 20).round(1), elo: 1460,
        protocol: "KoniBench Étage 2 v1.1 (170 OOD, Astra high) · #3 ex æquo",
        cost_key: "MP2_1",
        rationale: "Plan B / Co-finaliste Bêta 1 : record KoniBench global (67,1 %, 114/170, 3,64/5, #3 ex æquo avec Gemini 3.5 Flash & Mistral Medium 3.5) et record Bloc C Émotions (95,8 %, 23/24) + Bloc D Outils (87,5 %, 14/16). Limite : 34 % seulement sur S3 (3 erreurs consécutives) et 31,2 % (156/500) sur le balayage terrain des 500 exercices clean, où V2.3 le dépasse nettement.",
        extra: { "ollama_model" => "meka-primary2-1", "konibench_v1_1" => kb_p21, "sweep_500_clean" => sw21 }
      },
      {
        code: "MEKA-PRIMARY-2-2",
        name: "MEKA Primary 2.2 · Hybride Anti-Pattern (meka-primary2-2)",
        run_code: "MP2-2-SFT-HYBRIDE-E4B",
        ds_code: "MEKA-P2-2-SFT",
        status: "rejected",
        pass_rate: kb_p22["accepte_pct"], passed: kb_p22["accepted"], total: kb_p22["n"],
        pairs_ok: sw22["full_s3_ok"], pairs_tot: 500, geste: (kb_p22["note_moyenne_5"] * 20).round(1), elo: 1380,
        protocol: "KoniBench Étage 2 v1.1 (170 OOD, Astra high)",
        cost_key: "MP2_2",
        rationale: "Rejeté : malgré un record sur Bloc B Réponses intermédiaires (76,7 %, 23/30) et une naturalité améliorée (1,55/2, P50 1,21 s), la réécriture trop sèche/courte a fait chuter KoniBench de -10,6 pts (56,5 %), S3 de 34 %→14 %, Bloc C de 95,8 %→62,5 %, et le balayage 500 clean de 31,2 %→27,2 % (136/500).",
        extra: { "ollama_model" => "meka-primary2-2", "konibench_v1_1" => kb_p22, "sweep_500_clean" => sw22 }
      },
      {
        code: "MEKA-PRIMARY-2-3",
        name: "MEKA Primary 2.3-final · Chirurgical ep 2.0 (meka-primary2-3 · Candidat Bêta 1)",
        run_code: "MP2-3-SFT-HYBRIDE-E4B",
        ds_code: "MEKA-P2-3-SFT",
        status: "champion",
        pass_rate: kb_p23["accepte_pct"], passed: kb_p23["accepted"], total: kb_p23["n"],
        pairs_ok: sw23["full_s3_ok"], pairs_tot: 500, geste: (kb_p23["note_moyenne_5"] * 20).round(1), elo: 1475,
        protocol: "KoniBench Étage 2 v1.1 (170 OOD) + Balayage 500 clean (34,2 % record)",
        cost_key: "MP2_3",
        rationale: "Champion retenu pour Bêta 1 (checkpoint-260, ép 2,0, eval_loss=0,85055, Q4_K_M + Vision mmproj-F16, P50 1,36 s) : bat tous les modèles MEKA sur toutes les cibles chirurgicales — Bloc A OOD 64,0 % (+5 pts), S3 OOD 44,0 % (+10 pts vs V2.1, +30 pts vs V2.2), B-PARTIEL 100 % (3/3), Pensée critique 73,5 %, exactitude 1,57/2, guidage 1,44/2, et RECORD absolu sur les 500 exercices clean : 34,2 % (171/500, T4 96,0 %, Lecture +7,8 pts, erreurs math -21 %, absurdités matérielles -28 %). Seul retrait identifié : Bloc C Émotions (16/24 vs 23/24 V2.1, hérité des dialogues Bloc C courts de V2.2) — à rééquilibrer en V3.0 avec les logs réels Bêta 1.",
        extra: { "ollama_model" => "meka-primary2-3", "checkpoint" => "checkpoint-260 (ep 2.0)", "konibench_v1_1" => kb_p23, "sweep_500_clean" => sw23 }
      },
      {
        code: "MEKA-PRIMARY-2-3-EP15",
        name: "MEKA Primary 2.3-final · Checkpoint mi-époque 1.5 (meka-primary2-3-ep15)",
        run_code: "MP2-3-SFT-HYBRIDE-E4B",
        ds_code: "MEKA-P2-3-SFT",
        status: "in_review",
        pass_rate: kb_p23_15["accepte_pct"], passed: kb_p23_15["accepted"], total: kb_p23_15["n"],
        pairs_ok: nil, pairs_tot: nil, geste: (kb_p23_15["note_moyenne_5"] * 20).round(1), elo: 1455,
        protocol: "KoniBench Étage 2 v1.1 (170 OOD, Astra high)",
        cost_key: "MP2_3",
        rationale: "En revue (comparaison mi-époque demandée par Astra : checkpoint-195, ép 1,5, eval_loss=0,86713, P50 1,24 s). Records absolus sur S2 (90,0 %, 45/50), Maths (72,9 %, 62/85), exactitude (1,58/2), non-divulgation (1,84/2, 88,8 % parfaits) et naturalité (1,56/2), tout en confirmant Bloc A 64 % et Bloc C 16/24. Légèrement en retrait en transmission d'invariant (1,63/2 vs 1,79/2 à ép 2,0).",
        extra: { "ollama_model" => "meka-primary2-3-ep15", "checkpoint" => "checkpoint-195 (ep 1.5)", "konibench_v1_1" => kb_p23_15 }
      }
    ]

    result = {}
    defs.each do |d|
      tr = runs[d[:run_code]]
      ds = datasets[d[:ds_code]]
      mv = ModelVersion.find_or_initialize_by(code: d[:code])
      mv.assign_attributes(
        notion: @m01,
        training_run: tr,
        dataset_version: ds,
        decision_by: @eric,
        name: d[:name],
        architecture: "Gemma-4-E4B-it + LoRA r32 (Multimodal)",
        size_label: "4B (E4B)",
        quantized_ram_gb: 3.6,
        status: d[:status],
        strict_pass_rate: d[:pass_rate],
        strict_passed: d[:passed],
        strict_total: d[:total],
        pairs_passed: d[:pairs_ok],
        pairs_total: d[:pairs_tot],
        geste_score: d[:geste],
        false_touch_rate: 0.0,
        elo_like_score: d[:elo],
        decision_rationale: d[:rationale],
        decision_made_at: tr&.completed_at || Time.current,
        artifact_uri: tr&.artifact_location,
        metrics_summary: d[:extra].merge(
          "experiment_group" => tr&.experiment_group,
          "score_protocol" => d[:protocol],
          "best_eval_loss" => tr&.best_eval_loss&.to_f,
          "train_loss_finale" => tr&.final_train_loss&.to_f,
          "adapter_sha256" => tr&.adapter_sha256,
          "cost_breakdown" => phase_cost(d[:cost_key])
        ).compact
      )
      mv.save!
      result[d[:code]] = mv
      counts[:model_versions_upserted] += 1
    end
    result
  end

  def import_konibench_predictions!(models, counts)
    probes = read_json!(KB2_DIR.join("konibench_etage2_v1_1_scelle_170.json")).index_by { |p| p["probe_id"] }

    mapping = {
      "MEKA-PRIMARY-1-1" => "v1_1_meka_primary1",
      "MEKA-PRIMARY-2-0-SFT" => "v1_1_meka_primary2_sft",
      "MEKA-PRIMARY-2-0-DPO" => "v1_1_meka_primary2_dpo",
      "MEKA-PRIMARY-2-1" => "v1_1_meka_primary2_1_sft",
      "MEKA-PRIMARY-2-2" => "v1_1_meka_primary2_2_sft",
      "MEKA-PRIMARY-2-3" => "meka_primary2_3_v1_1",
      "MEKA-PRIMARY-2-3-EP15" => "meka_primary2_3_ep15_v1_1"
    }

    now = Time.current
    mapping.each do |mcode, tag|
      mv = models[mcode]
      next unless mv
      run_dir = KB2_DIR.join("runs", tag)
      pred_p = run_dir.join("predictions_170.jsonl")
      not_p = run_dir.join("notations_170_astra63_high.jsonl")
      next unless pred_p.exist? && not_p.exist?

      preds_by_id = read_jsonl!(pred_p).index_by { |r| r["probe_id"] }
      nots_by_id = read_jsonl!(not_p).index_by { |r| r["probe_id"] }
      existing = ModelPrediction.where(model_version_id: mv.id, benchmark_name: "KONIBENCH_ETAGE2_V1_1").index_by(&:case_code)
      to_insert = []

      probes.each do |pid, pr|
        pred = preds_by_id[pid]
        nota = nots_by_id[pid]
        next unless pred && nota

        turns = Array(pred["turns"])
        tools = turns.flat_map { |t| Array(t["tool_calls"]).map { |tc| tc.dig("function", "name") || tc["name"] } }.compact.uniq
        avg_lat_ms = turns.any? ? ((turns.sum { |t| t["latency_s"].to_f } / turns.size) * 1000).round : nil
        last_reply = turns.last&.dig("assistant").to_s
        first_reply = turns.first&.dig("assistant").to_s

        attrs = {
          model_version_id: mv.id,
          benchmark_name: "KONIBENCH_ETAGE2_V1_1",
          case_code: pid,
          sub_notion: pr["unit"],
          prompt_snapshot: pr["prompt"].to_s.truncate(1000),
          constat_geste: "#{pr['bloc']} · #{pr['discipline']} · #{nota['verdict']} (#{nota['note_5']}/5)",
          obstacle: Array(nota["blocking"]).join(", ").presence || (nota["verdict"] == "ACCEPTE" ? "aucun" : "note<4"),
          outil: tools.any? ? tools.join(", ") : "parole_seule",
          message_enfant: (turns.size > 1 ? "[T1] #{first_reply.truncate(180)} | [T#{turns.size}] #{last_reply.truncate(220)}" : last_reply.truncate(400)),
          raw_output: turns.map { |t| "T#{t['turn']} [#{t['statut']}/#{t['politique_tour']}] Enfant: #{t['child']}\nMEKA: #{t['assistant']}" }.join("\n\n"),
          auto_checks: {
            "bloc" => pr["bloc"],
            "discipline" => pr["discipline"],
            "unit" => pr["unit"],
            "scenario_bloc_a" => pr["scenario_bloc_a"],
            "notation_konibench" => {
              "judge_model" => "gpt-6.3-astra (effort=high)",
              "verdict" => nota["verdict"],
              "note_5" => nota["note_5"],
              "scores" => nota["scores"],
              "blocking" => nota["blocking"],
              "defauts_majeurs" => nota["defauts_majeurs"],
              "justification" => nota["justification"],
              "det" => nota["det"]
            }
          },
          passed_strict: (nota["verdict"] == "ACCEPTE"),
          latency_ms: avg_lat_ms,
          tokens_generated: nil,
          created_at: now,
          updated_at: now
        }

        if existing[pid]
          existing[pid].update!(attrs.except(:created_at))
        else
          to_insert << attrs
        end
        counts[:predictions_upserted] += 1
      end

      to_insert.each_slice(200) { |slice| ModelPrediction.insert_all!(slice) } if to_insert.any?
    end
  end

  def backfill_previous_exp_costs!(counts)
    prev = @costs["PREV_EXPS"] || {}
    mapping = {
      "EXP11-CI-E4B" => { mv: "EXP11-CI-E4B-214", ds: "EXP11-CI-SFT" },
      "EXP12-CI-V2-E4B" => { mv: "EXP12-CI-V2-E4B", ds: "EXP12-CI-V2-SFT" },
      "EXP13-CI-V3-PROPRE-E4B" => { mv: "EXP13-CI-V3-PROPRE-E4B", ds: "EXP13-CI-V3-PROPRE-SFT" },
      "EXP14-CI-V4-PROPRE-E4B" => { mv: "EXP14-CI-V4-PROPRE-E4B", ds: "EXP14-CI-V4-PROPRE-SFT" },
      "EXP15-CI-V4-FUSION-R32-E4B" => { mv: "EXP15-CI-V4-FUSION-R32-E4B", ds: "EXP15-CI-V4-FUSION-PROPRE-SFT" }
    }
    mapping.each do |run_code, refs|
      c = prev[run_code]
      next unless c
      if (tr = TrainingRun.find_by(code: run_code))
        tr.update!(hyperparameters: tr.hyperparameters.merge("cost_breakdown" => c))
        counts[:previous_exps_cost_backfilled] += 1
      end
      if (mv = ModelVersion.find_by(code: refs[:mv]))
        mv.update!(metrics_summary: mv.metrics_summary.merge("cost_breakdown" => c))
      end
      if (ds = DatasetVersion.find_by(code: refs[:ds]))
        ds.update!(metadata: ds.metadata.merge("cost_breakdown" => c))
      end
    end

    # Backfill des courbes train_loss sur EXP-05, EXP-06 et EXP11 à partir des logs / trainer_state d'origine
    exps_root = @exp17_dir.dirname
    legacy_sources = {
      "EXP-05-V2-E2B" => { json: exps_root.join("05_lora_n01_v2/resultats_entrainement_t4/mekalab-n01-v2-full-c4215903/selection/trainer_state.json"), key: "log_history" },
      "EXP-06-V3-E2B" => { log: exps_root.join("06_lora_n01_v3/lot_entrainement_v3/resultats_t4/mekalab-n01-v3-full-217c4e/journaux/train.log") },
      "EXP11-CI-E4B" => { json: exps_root.join("11_ci_v1_synthetique/resultats_gpu/mekalab-ci-v1-593fe35348/entrainement.json"), key: "trace" }
    }
    legacy_sources.each do |code, src|
      tr = TrainingRun.find_by(code: code)
      next unless tr
      pts = if src[:json]&.exist?
              extract_trace_eval_points(read_json_optional(src[:json])[src[:key]], tr.best_eval_loss)
            elsif src[:log]&.exist?
              parse_eval_log_points(src[:log], tr.best_eval_loss)
            else
              []
            end
      tr.update!(epoch_metrics: pts) if pts.any?
    end
  end

  def record_import_batch!(counts)
    batch = ImportBatch.find_or_initialize_by(bundle_name: "exp17_meka_primary_1_to_2_3_with_costs")
    batch.assign_attributes(
      user: @eric,
      source: "cli_rake",
      payload_sha256: Digest::SHA256.file(@exp17_dir.join("per_version_costs_audit.json")).hexdigest,
      status: "completed",
      counts: counts,
      log_summary: "Import complet lignée MEKA Primary 1.0 → 2.3-final (11 datasets, 11 runs SFT/DPO, 10 modèles, 1 190 prédictions KoniBench Étage 2 v1.1 notées Astra, 4 204 exemples V2.1/V2.3, coûts exacts API + Colab + équivalent API Antigravity).",
      imported_at: Time.current,
      sync_report: {
        "audit_date" => "2026-12-18",
        "period" => "2026-12-04 -> 2026-12-18",
        "financial_summary_usd" => {
          "this_chat_direct_paid_usd" => 381.60,
          "this_chat_antigravity_api_equiv_usd" => 590.99,
          "this_chat_total_api_equiv_usd" => 972.59,
          "previous_chats_direct_paid_usd" => 141.21,
          "previous_chats_antigravity_api_equiv_usd" => 304.19,
          "previous_chats_total_api_equiv_usd" => 445.41,
          "grand_total_external_apis_usd" => 509.23,
          "grand_total_colab_consumed_usd" => 13.59,
          "grand_total_colab_cu_consumed" => 135.86,
          "grand_total_colab_cu_remaining" => 64.14,
          "grand_total_direct_paid_usd" => 522.82,
          "grand_total_antigravity_api_equiv_usd" => 895.18,
          "grand_total_antigravity_no_cache_usd" => 3898.91,
          "grand_total_api_equiv_with_cache_usd" => 1417.99,
          "grand_total_api_equiv_no_cache_usd" => 4421.72,
          "grand_total_antigravity_tokens" => 1_157_821_618
        },
        "per_version_costs" => @costs
      }
    )
    batch.save!
  end
end
