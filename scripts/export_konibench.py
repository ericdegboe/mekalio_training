"""Rebuild the public cloud-only aggregates from the sealed v1.1 evaluation."""
import hashlib
import json
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT.parent / "meka_01/experiences/17_meka_primary_1/konibench_primary/etage2"
RUNS = SOURCE / "runs"
OUTPUT = ROOT / "public/lab/konibench-primary-v1-1.json"

PROVIDERS = {
    "GPT-6.2 Sol": "OpenAI",
    "Claude Sonnet 5.5": "Anthropic",
    "Gemini 3.5 Flash": "Google",
    "Mistral Medium 3.5": "Mistral AI",
    "DeepSeek V4.1 Flash": "DeepSeek",
    "Qwen 3.5 Plus": "Alibaba",
}
SUBJECTS = {"MATH": "Mathématiques", "LECTURE": "Lecture et écriture", "PENSEE_CRITIQUE": "Pensée critique"}
BLOCKS = {"A": "Séances guidées", "B": "Réponses intermédiaires", "C": "Émotions et blocages", "D": "Choix des outils"}
TOTAL = "Ensemble du test"


def check(condition, message):
    if not condition:
        raise ValueError(message)


def groups(row):
    return TOTAL, SUBJECTS[row["discipline"]], BLOCKS[row["bloc"][0]]


def aggregate(entry, cases, counts, guided_ids):
    model = entry["model"].removesuffix(" *")
    source = RUNS / entry["tag"] / "notations_170_astra63_high.jsonl"
    rows = [json.loads(line) for line in source.read_text().splitlines() if line.strip()]
    check(len(rows) == entry["n"] == len(cases) and {r["probe_id"] for r in rows} == cases.keys(), model)
    scores = {key: {"acceptees": 0, "somme_notes": 0} for key in counts}
    for row in rows:
        check(groups(row) == cases[row["probe_id"]], model)
        accepted = row["verdict"] == "ACCEPTE"
        check(row["verdict"] in ("ACCEPTE", "REJETE") and accepted == (row["note_5"] >= 4), model)
        for key in groups(row):
            scores[key]["acceptees"] += int(accepted)
            scores[key]["somme_notes"] += row["note_5"]
    check(scores[TOTAL]["acceptees"] == entry["acc"], model)
    check(round(scores[TOTAL]["somme_notes"] / counts[TOTAL], 2) == entry["mean5"], model)
    for code, key in BLOCKS.items():
        check(round(100 * scores[key]["acceptees"] / counts[key], 1) == entry[f"bloc_{code.lower()}_pct"], model)
    criteria = {}
    for criterion, mean in entry["crits"].items():
        values = [r["scores"][criterion] for r in rows if r["scores"][criterion] is not None]
        check(round(sum(values) / len(values), 2) == mean, model)
        criteria[criterion] = {"effectif": len(values), "somme": sum(values)}
    guided = [row for row in rows if row["probe_id"] in guided_ids]
    distribution = Counter(row["note_5"] for row in guided)
    check(len(guided) == 25 and distribution.keys() <= set(range(1, 6)), model)
    check(all(row["scores"]["suivi_etapes_et_emotions"] is None for row in guided), model)
    return {
        "modele": model, "fournisseur": PROVIDERS[model], "scores": scores, "criteres_sur_2": criteria,
        "maths_trois_erreurs": {str(note): distribution[note] for note in range(1, 6)},
    }


def main():
    manifest = json.loads((SOURCE / "manifest_konibench_etage2_v1_1.json").read_text())
    dataset = (SOURCE / manifest["dataset_file"]).read_bytes()
    check(hashlib.sha256(dataset).hexdigest() == manifest["sha256"], "Unexpected dataset")
    probes = json.loads(dataset)
    cases = {row["probe_id"]: groups(row) for row in probes}
    guided_ids = {row["probe_id"] for row in probes if row["bloc"].startswith("A")
                  and row["discipline"] == "MATH" and row["scenario_bloc_a"] == "S3"}
    check(len(guided_ids) == 25, "Unexpected guided maths sample size")
    counts = {TOTAL: 170, **dict(zip(SUBJECTS.values(), (85, 51, 34))), **dict(zip(BLOCKS.values(), (100, 30, 24, 16)))}
    check(Counter(key for group in cases.values() for key in group) == counts, "Unexpected sample sizes")
    board = json.loads((RUNS / "leaderboard_global_v1_1.json").read_text())["leaderboard"]
    results = [aggregate(row, cases, counts, guided_ids) for row in board if row["league"] == "Ligue 2 (Cloud)"]
    check(len(results) == len(PROVIDERS) == len({row["modele"] for row in results}), "Incomplete cloud results")
    public = {
        "benchmark": "KoniBench Primary · Hybride et transmission v1.1",
        "date_utc": "2026-12-15",
        "juge": "GPT-6.3 Astra",
        "effort": "high",
        "perimetre": "Cloud uniquement · sorties brutes avant correction par l’application",
        "jeu_sha256": manifest["sha256"],
        "regle": "Chaque scénario compte une fois. Taux = acceptées / situations. Note moyenne sur 5 = somme_notes / situations. Les critères non applicables sont exclus.",
        "maths_trois_erreurs": "Nombre de séances par note sur 5, pour les 25 séances guidées de mathématiques avec trois erreurs puis une réussite.",
        "situations": counts,
        "resultats": results,
    }
    OUTPUT.write_text(json.dumps(public, ensure_ascii=False, indent=2) + "\n")
    for row in results:
        print(row["modele"], row["scores"][TOTAL])


if __name__ == "__main__":
    main()
