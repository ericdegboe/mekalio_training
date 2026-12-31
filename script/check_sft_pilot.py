"""Offline check of the exact locked Rails rows. Read JSON from stdin, never open a database."""
import json
import sys
from collections import Counter
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from sft_v2.contract import canonical_digest, compute_rails_projection_sha256, load_excluded_units_55, sanitize_exercise_record, sanitize_graph
from sft_v2.export_pilot import expected_referenced_unit_codes, is_text_usable_reading
from sft_v2.verify_sft_clean import load_konibench_6grams, verify_export_bundle, six_word_ngrams


def check(data):
    excluded = load_excluded_units_55()
    if excluded != set(data["excluded_units"]):
        raise ValueError("Exclusions Rails et SFT différentes")
    probe = set(data["reserved_memory_probe_units"])
    if len(probe) != 18 or probe & excluded:
        raise ValueError("Réserve mémoire incohérente")
    excluded = excluded | probe
    count, grams = load_konibench_6grams()
    rows = []
    for raw in data["exercises"]:
        row = sanitize_exercise_record(raw, excluded)
        if not is_text_usable_reading(raw) or row["format_question"] != raw["rails_format"]:
            raise ValueError("Présentation SFT incompatible pour " + raw["exercise_code"])
        for field in row["visible_sft"]["fields"]:
            for text in [field["label"], *field["options"]]:
                if any(g in grams for g in six_word_ngrams(str(text))):
                    raise ValueError("Reprise dans un choix ou un libellé de " + raw["exercise_code"])
        rows.append(row)
    graph = sanitize_graph(data["relations"], data["bridges"], excluded)
    preview = {"simulation_only": True, "graph": graph, "exercises": rows}
    codes = expected_referenced_unit_codes(preview)
    titles = {code: data["unit_titles"][code] for code in sorted(codes)}
    preview["authorized_unit_titles"] = titles
    result = verify_export_bundle(preview, excluded_units=excluded, kb_6grams=grams, require_authorized=False)
    if not result["passed"]:
        raise ValueError(result["errors"][0])
    blocks = [b["block_key"] for row in rows for b in row["purge_provenance"]["purged_blocks"]]
    units = {row["unit_code"] for row in rows for block in row["purge_provenance"]["purged_blocks"]
             if block["block_key"] == "review"}
    if (count != 270 or len(rows) != 60 or len(units) != 8
            or Counter(blocks) != {"review": 21, "memory_recall": 2}):
        raise ValueError("Contrôle de la sélection refusé")
    return {"projection_sha256": compute_rails_projection_sha256(preview), "konibench_cards": count,
            "unit_titles_sha256": canonical_digest(titles),
            "purged_blocks": Counter(blocks), "purged_units": len(units), "graph": graph["stats"],
            "six_word_hits": result["konibench_6word_hits"]}


if __name__ == "__main__":
    print(json.dumps(check(json.load(sys.stdin))))
