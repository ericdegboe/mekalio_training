"""Paquet historique MEKA v0 + H001 pour l'import Rails. Hors ligne, sans accès à la base."""
import argparse
import hashlib
import json
import os
import runpy
import shutil
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[2]
TRAIN = ROOT / "entrainement/meka_sft_v0"
MODEL = TRAIN / "resultats_v0"
PILOT = ROOT / "sft_v2/runs/pilote_60_v4"
APP = PILOT.with_name("app_sft_minirun24_v4")
DEV = ROOT / "konibench_v2/runs/dev_30_peft_v0_l4"
FIXED = TRAIN.with_name("meka_sft_v0_diag_abcd")
ABCD = FIXED / "resultats_l4_8a5gy_jk"
LIVE = TRAIN.with_name("meka_sft_v0_seances_abc")
DATASET = "MEKA-SFT-v0"
# Pin the six original inventories before using any file names or loading the v0 validator.
INVENTORIES = {
    TRAIN: "30bc5098f8bbb9e90fa3804821973c861a1c06e8c96b532659e71d91c348fd46",
    MODEL: "75b4d6c0e1ab2427e24f3e39c80e71c54c3c2daf67c999c7ed660767f86aef92",
    DEV: "328cb2dc08034b8ae29b517339606b96694aecdcbd57c57130050a3f8a2c625d",
    FIXED: "38051fdc152a3b36bf9499363fe13df3781e741d01ed9f64356b780017ee26d7",
    ABCD: "51518dd5cca4c01d3ff016fa1f718f749651764098d060bbceaa465cb11c86ee",
    LIVE: "fdd371eeb81d462924cac039f07334f3bce02248d6284a69603db547101de0a2",
}


def check(ok, context):
    if not ok:
        raise ValueError(f"Source v0 incohérente · {context}")


def verify(path, digest):
    with path.open("rb") as source:
        check(hashlib.file_digest(source, "sha256").hexdigest() == digest, path.name)


def digest(obj):
    return hashlib.sha256(json.dumps(obj, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def load(path):
    return json.loads(path.read_bytes())


def lines(path):
    return [json.loads(line) for line in path.read_bytes().splitlines() if line]


def save(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("x", encoding="utf-8") as stream:
        if path.suffix == ".jsonl":
            for row in data:
                stream.write(json.dumps(row, ensure_ascii=False, separators=(",", ":")) + "\n")
        else:
            stream.write(json.dumps(data, ensure_ascii=False, indent=2) + "\n")


def copy(directory, *paths):
    directory.mkdir(parents=True, exist_ok=True)
    for path in paths:
        shutil.copyfile(path, directory / path.name)


def conversations(root, target, refs, sources):
    app = root == APP
    voices = {v["conversation_id"]: v for v in lines(root / ("sft_voice.jsonl" if app else "sft_student.jsonl"))}
    traces = {v["conversation_id"]: v for v in lines(root / "sft_traces.jsonl")} if app else {}
    decisions = lines(root / "sft_decisions.jsonl") if app else []
    rows = []
    for audit in lines(root / "sft_audit.jsonl"):
        cid = audit["conversation_id"]
        ref = refs[audit["exercise_code"]]
        teacher = audit["prive_professeur_sha256"]
        check(teacher == digest(ref["prive_professeur"]) and ref["revision"] == audit["revision"], cid)
        messages = voices.get(cid, {}).get("messages", [])
        judge = audit["voice_judge"] if app else audit
        check(audit["admitted"] == bool(messages), cid)
        if messages:
            check(digest(messages) == judge["judged_messages_sha256"], cid)
            sources[cid] = (target.name, cid, messages, ref)
        trace = {"audit": audit}
        if app and messages:
            trace["app"] = traces[cid]
            trace["decisions"] = [d for d in decisions if d["conversation_id"] == cid]
            for d in trace["decisions"]:
                sources[d["decision_id"]] = (target.name, cid, d["messages"], ref)
        rows.append(dict(code=cid, exercise_code=audit["exercise_code"], exercise_revision=audit["revision"],
            private_teacher_context_sha256=teacher, grade=audit["classe"], subject=audit["matiere"],
            mode=audit["mode"], status="admitted" if messages else "rejected", turn_count=audit["turns_count"],
            messages=messages, trace=trace, score_pct=(judge["scored"] if app else judge)["score_pct"],
            rejection_reason=audit["rejection_reason"]))
    check((len(rows), len(voices)) == ((24, 20) if app else (344, 343)), root.name)
    save(target / "conversations.jsonl", rows)


def export_dataset(target, manifest, lots, sources):
    save(target / "manifest.json", dict(code=DATASET, name="MEKA SFT v0", status="frozen", source_manifest=manifest))
    rows = []
    for split, examples in lots.items():
        for item in examples:
            code, kind = item["id"], item["type"]
            run, conversation, messages, ref = sources[code]
            check((messages, conversation, ref["revision"], ref["exercise_code"], ref["unit_code"]) ==
                  (item["messages"], item["conversation_id"], item["revision"], item["exercice"], item["unite"]), code)
            decision = kind == "decision"
            count = len(item["zones"])
            trajectory = "decision_support" if decision else "non renseigné"
            if kind in ("app", "app_memory"):
                states = (json.JSONDecoder().raw_decode(m["content"].split("\n", 1)[1])[0] for m in messages[1::2])
                trajectory = " → ".join(s["contexte_app"]["mode_attendu"] for s in states)
            rows.append(dict(code=code, conversation_code=conversation, run_code=run, split=split,
                item_kind="decision" if decision else "voice", format="decision_support" if decision else ("B" if count > 1 else "A"),
                messages=messages, turn_count=count, token_count=len(item["input_ids"]),
                assistant_token_count=sum(end - start for start, end in item["zones"]), trajectory=trajectory))
    save(target / "items.jsonl", rows)


def prepare(output):
    # Exclude caches. Only the public dataset and the explicitly listed evidence are portable.
    pins = {}
    for directory, pinned in INVENTORIES.items():
        inventory = directory / "SHA256SUMS"
        verify(inventory, pinned)
        for line in inventory.read_text().splitlines():
            sha, name = line.split("  ", 1)
            if not name.endswith(".sqlite"):
                verify(directory / name, sha)
                pins[directory / name] = sha
    for path, sha in (
        (PILOT / "run_summary.json", "af49070e2be8d0ad6ae882d195afb4ffbffc476e37382cc498ae3cf212b0c82b"),
        (PILOT / "resume_manifest.json", "2d7fea185f5c90241170095383ee11bd453a22aa6c5f1e0dd989534dbdcd843f"),
        (APP / "run_summary.json", "e3984546d117f024e5f3d3dd26271c855e0bfbdf4b9f782cb6c19a96f123e392"),
        (APP / "resume_provenance.json", "8770895b620514261d512467f1c9ff1423ebd871c571aca48bce0b02ba423ed2"),
    ):
        verify(path, sha)

    dataset = output / "datasets" / DATASET
    model = output / "models" / DATASET
    training = load(MODEL / "entrainement.json")
    archive = TRAIN / "MEKA_SFT_v0_donnees.zip"
    # Reuse the exact, standard-library-only validator from the training notebook.
    tools = runpy.run_path(str(TRAIN / "src/controle.py"))
    manifest, lots = tools["ouvrir_lot"](archive.read_bytes(), pins[archive])
    for name, sha in manifest["sources"].items():
        verify(ROOT / name, sha)
    auth = "meka_admin/config/meka/sft_release.json"
    release = load(ROOT / auth)
    refs = {row["exercise_code"]: row for row in load(PILOT / "export_authorized_60.json")["exercises"]}
    check(len(refs) == 60 and {k: x["revision"] for k, x in refs.items()} == release["exercises"], "révisions")
    check(all(x["status"] == "approved" and x["training_allowed"] for x in refs.values()), "droits historiques")
    check(training["lot"] == manifest["lot"] and training["zip_sha256"] == pins[archive] and not training["retraits"], "entraînement")
    check(training["ids"] == {s: [v["id"] for v in rows] for s, rows in lots.items()}, "identifiants appris")
    decision = TRAIN / "accord_global/MEKA_avis_Colab.json"
    verify(decision, training["avis_sha256"])
    adapter = pins[MODEL / "adaptateur/adapter_model.safetensors"]
    summary = load(DEV / "CONTROLE_APPARIE.json")
    verification = load(DEV / "traces_l4/verification.json")
    fixed = load(ABCD / "RESULTATS_ABCD.json")
    dynamic = load(LIVE / "run_l4/MESURES.json")
    check(verification["adapter_sha256"] == fixed["meta"]["adapter_sha256"] == adapter, "adaptateur")
    check(all(t["tutor_raw_response"]["meka_meta"]["adapter_sha256"] == adapter
              for s in load(LIVE / "run_l4/sessions.json") for t in s["turns"]), "poids du rejeu")

    h0, h1 = (output / "hypotheses" / h for h in ("H000", "H001"))
    historic = dict(retrospective=True, status="completed", budget_micro_usd=None, colab_budget=None,
                    success_criteria="Reconstitution historique. Aucun seuil chiffré fixé avant ces essais.")
    save(h0 / "hypothesis.json", dict(**historic, code="H000", title="MEKA v0 · Premier LoRA",
        hypothesis="Quel comportement observe-t-on avec le premier adaptateur MEKA comparé à la base seule ?",
        rationale="Conserver une référence reproductible avant les essais suivants.",
        baseline="Gemma 4 E4B IT 4 bits, sans adaptateur", verdict="inconclusive",
        findings="Sur dev_30, le score moyen passe de 34,70 % à 42,96 %. Le gain se concentre sur les clôtures. MEKA répète sa réponse dans 8 séances sur 10.",
        limitations="Intervalle exploratoire du gain de −4,7 à +22,3 points. Élèves simulés. La relecture des 46 dialogues était un accord global.",
        decision="Conserver le premier passage, checkpoint-39, comme référence.",
        next_question="La présentation de l’historique peut-elle réduire les répétitions à poids constants ?"))
    save(h1 / "hypothesis.json", dict(**historic, code="H001", title="Influence du format de l’historique",
        hypothesis="Présenter les échanges en messages successifs réduit-il les répétitions du tuteur ?",
        rationale="Le format initial produit 37 copies consécutives sur 57 transitions dans les dix séances de développement.",
        baseline="MEKA v0 · A, historique intégré au dernier message", verdict="supported",
        findings="Sur 51 situations fixes, B réduit les alertes de 14 à 5. Sur les huit séances qui bouclaient, les copies passent de 37/54 en A à 4/33 en B. Sol atteint la réponse finale dans 4/8 parcours en B contre 0/8 en A.",
        limitations="Échecs connus, sans nouveau score officiel. Des alternances entre questions résolues et des erreurs de raisonnement persistent.",
        decision="Conserver les poids v0. Retenir provisoirement B en Chat et C en App, avec les approches déjà essayées.",
        next_question="L’élève peut-il réussir après plusieurs guidages sans divulgation ni erreur du tuteur ?"))

    def run(n, title, kind, cost, config, results, **extra):
        code = f"RUN-{n:03d}"
        folder = (h0 if n <= 4 else h1) / "runs" / code
        save(folder / "manifest.json", dict(code=code, title=title, kind=kind, cost_micro_usd=cost,
            status=extra.pop("status", "completed"), config=config, results=results, **extra))
        return folder

    def report(folder, source, links):
        # Keep the original digest visible when adjusting links to the extracted archive.
        text = source.read_text().replace("[ZIP original](MEKA_SFT_v0_ww6_b46c.zip)", "ZIP original")
        text = text.replace("la copie extraite et l’archive depuis ce dossier", "le paquet extrait depuis sa racine")
        for before, after in links.items():
            text = text.replace(f"]({before})", f"]({os.path.relpath(after, folder)})")
        (folder / source.name).write_text(f"{text}\n\n*Liens adaptés au paquet. SHA-256 du rapport source `{pins[source]}`.*\n")

    p, a = (load(d / "run_summary.json") for d in (PILOT, APP))
    previous = load(PILOT / "resume_manifest.json")
    previous.update(source_dir="sft_v2/runs/pilote_60_v3", target_dir="sft_v2/runs/pilote_60_v4")
    resume = load(APP / "resume_provenance.json")
    shared = dict(release=release["version"], release_sha256=manifest["sources"][auth],
                  projection_sha256=release["check"]["projection_sha256"])
    sources = {}
    first = run(1, "Distillation des 60 exercices · v4", "distillation", p["cumulative_cost_micro_usd"],
        dict(**shared, source=PILOT.name, plan_sha256=p["plan_sha256"]),
        dict(planned=360, processed=344, admitted=343, rejected=1, chat_selected=135, legacy_app_excluded=208,
             budget_stopped=True, previous_cost_micro_usd=previous["carried_cumulative_cost_micro_usd"]),
        status="interrupted", finished_at=p["finished_at"])
    conversations(PILOT, first, refs, sources)
    save(first / "resume_manifest.json", previous)
    copy(first, PILOT / "run_summary.json", PILOT / "export_authorized_60.json")
    # v4 ledger includes v2/v3 preserved examples. Count these costs only once.
    extra = a["budget_control"]["cumulative_cost_micro_usd"] - resume["preserved_20_historical_cost_micro_usd"]
    total = resume["historical_v2_total_cost_micro_usd"] + resume["historical_v3_additional_cost_micro_usd"] + extra
    check(total == 4_880_344, "coût App")
    second = run(2, "App · 24 parcours sur le moteur Rails", "distillation", total,
        dict(**shared, source=APP.name, models=a["models"], contract_sha256=a["contract_sha256"]),
        dict(processed=24, admitted=20, rejected=4, support_decisions=23, additional_v4_micro_usd=extra,
             ledger_v4_micro_usd=a["budget_control"]["cumulative_cost_micro_usd"]), finished_at=a["finished_at"])
    conversations(APP, second, refs, sources)
    copy(second, APP / "run_summary.json", APP / "resume_provenance.json")
    export_dataset(dataset, manifest, lots, sources)
    with ZipFile(archive) as blob:
        for name in ("tokens.jsonl", "train.jsonl", "validation.jsonl"):
            (dataset / name).write_bytes(blob.read(name))
    # Colab checks the ZIP itself, including the original compression and timestamps.
    copy(dataset, archive, decision, decision.with_name("ACCORD.md"))

    base = dict(base_model_ref=training["modele"], base_revision=training["revision"])
    third = run(3, "MEKA v0 · Entraînement QLoRA", "training", 0,
        dict(**base, **training["parametres"], gpu=training["gpu"], versions=training["versions"], model_path="models/MEKA-SFT-v0"),
        dict(checkpoint=training["checkpoint"], initial_loss=training["perte_initiale"], validation_loss=training["perte_validation"],
             duration_seconds=training["secondes"], approval="Accord global après survol des 46 dialogues."),
        dataset_code=DATASET, adapter_sha256=adapter, colab_units=0.55)
    report(third, MODEL / "BILAN.md", {
        "../MEKA_SFT_v0_donnees.zip": dataset / "manifest.json", "../accord_global/ACCORD.md": dataset / "ACCORD.md",
        "../MEKA_SFT_v0_Colab.ipynb": model / "notebook.ipynb", "entrainement.json": model / "training.json",
        "adaptateur/": model / "adapter",
    })
    copy(model / "adapter", *(MODEL / f for f in training["fichiers"]))
    shutil.copyfile(MODEL / "entrainement.json", model / "training.json")
    shutil.copyfile(TRAIN / "MEKA_SFT_v0_Colab.ipynb", model / "notebook.ipynb")

    evaluated = dict(source_model_run_code="RUN-003")
    fourth = run(4, "Gemma et MEKA v0 · dev_30", "evaluation", round(summary["api"]["total"] * 1_000_000),
        dict(**base, scope="dev_30", judge="GPT-6.3 Astra", simulator="GPT-6.2 Sol"),
        dict(**summary["global"], base_pct=34.70, meka_pct=42.96, gain_points=8.26), colab_units=0.69, **evaluated)
    report(fourth, DEV / "BILAN.md", {"traces_l4/verification.json": fourth / "verification.json",
                                      "SHA256SUMS": output / "SHA256SUMS"})
    copy(fourth, *(DEV / name for name in ("COMPARAISON.html", "FEUILLE_RELECTURE_AVEUGLE.md",
                                          "ANALYSE_MEKA_SFT_V0_DEV30.md", "CONTROLE_APPARIE.json", "ANALYSE_MEKA_SFT_V0_DEV30.json",
                                          "pilot_judged.json", "traces_l4/verification.json")))
    fifth = run(5, "Historique fixe · Diagnostic A/B/C/D", "diagnostic", 0,
        dict(**base, cases=51, gpu="NVIDIA L4", max_tokens=512, credit_basis="Écart du solde affiché."),
        dict(generations=fixed["meta"]["n_generations"], **{f"alerts_{k}": row["any_repeat_n"]
             for k, row in fixed["summary"]["by_condition"].items()}), colab_units=0.84, **evaluated)
    copy(fifth, ABCD / "RESULTATS_ABCD.json", ABCD / "BILAN_ASTRA.md", ABCD / "COMPARAISON_ABCD.html",
         ABCD / "RAPPORT_DIAG_ABCD.md", FIXED / "scenarios_abcd.json",
         FIXED / "MEKA_SFT_v0_diag_abcd_Colab.ipynb")
    sixth = run(6, "Séances complètes · Rejeu A/B/C", "diagnostic", dynamic["campagne"]["micro_usd"],
        dict(**base, gpu="NVIDIA L4", simulator="GPT-6.2 Sol", credit_basis="Estimation à 2,73 unités par heure."),
        dict(paths=21, generations=119, calls=44, copies_A="37/54", copies_B="4/33", finals_A="0/8", finals_B="4/8"),
        colab_units=0.68, **evaluated)
    report(sixth, LIVE / "run_l4/BILAN.md", {"../../../konibench_v2/runs/dev_30_peft_v0_l4/BILAN.md": fourth / "BILAN.md"})
    copy(sixth, LIVE / "MEKA_v0_dev8_ABC.ipynb", LIVE / "rejouer.py", LIVE / "comparer.py",
         *(LIVE / "run_l4" / f for f in ("sessions.json", "MESURES.json", "sol.json", "COMPARAISON_ABC.html")))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", required=True, type=Path, help="Dossier neuf ou vide")
    args = parser.parse_args()
    os.umask(0o077)
    check(not args.output.exists() or not any(args.output.iterdir()), "Le dossier de destination doit être vide")
    prepare(args.output)
    with (args.output / "SHA256SUMS").open("x", encoding="utf-8") as inventory:
        for file in sorted(args.output.rglob("*")):
            if file.is_file() and file.name != "SHA256SUMS":
                with file.open("rb") as source:
                    sha = hashlib.file_digest(source, "sha256").hexdigest()
                inventory.write(f"{sha}  {file.relative_to(args.output).as_posix()}\n")
    print(f"MEKA v0 + H001 · Paquet historique prêt dans {args.output}")
