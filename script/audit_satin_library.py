#!/usr/bin/env python3
"""Reconcile the generated SVG inventory and the local, illustrated PNG catalogue."""
import argparse
from collections import Counter, defaultdict
from hashlib import sha256
import json
from pathlib import Path

from PIL import Image


def read_json(path):
    return json.loads(path.read_text())


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def audit(inventory, pack, baseline):
    catalogue = read_json(pack / "catalogue.json")
    entries = catalogue["assets"]
    by_id = {entry["id"]: entry for entry in entries}
    assert len(by_id) == len(entries), "Identifiant 3D dupliqué"

    files = set()
    hashes = {}
    modes = Counter()
    corner_exceptions = []
    for entry in entries:
        if "reuse" in entry:
            original = by_id[entry["reuse"]]
            assert "reuse" not in original, entry["id"]
            continue
        png = pack / entry["wave"] / f'{entry["id"]}.png'
        files.add(png)
        checksum = digest(png)
        assert checksum not in hashes, (png, hashes.get(checksum))
        hashes[checksum] = png
        expected = "RGB" if entry.get("presentation") == "scene" else "RGBA"
        with Image.open(png) as image:
            assert image.format == "PNG" and image.mode == expected, png
            image.verify()
        with Image.open(png) as image:
            modes[image.mode] += 1
            if image.mode == "RGBA":
                alpha = image.getchannel("A")
                assert alpha.getextrema()[0] == 0, png
                corners = [alpha.getpixel((x, y)) for x in (0, image.width - 1) for y in (0, image.height - 1)]
                if any(corners):
                    assert png.resolve() in baseline and max(corners) <= 2, (png, corners)
                    corner_exceptions.append(png.name)
            else:
                bounds = [(0, 0, image.width, 1), (0, image.height - 1, image.width, image.height),
                          (0, 0, 1, image.height), (image.width - 1, 0, image.width, image.height)]
                for box in bounds:
                    border = image.crop(box)
                    white = border.convert("L").histogram()[255]
                    assert white < border.width * border.height * .07, (png, box)

    disk_files = set(pack.glob("*/*.png"))
    assert disk_files == files, {"orphans": sorted(disk_files - files), "missing": sorted(files - disk_files)}
    assert not list(pack.rglob("*.webp")), "Le pack local doit rester en PNG"

    links = {entry["svg_id"]: {"assets": [entry["id"]], "preview": entry["id"]}
             for entry in entries if "svg_id" in entry}
    links.update(catalogue["svg_links"])
    for key, link in links.items():
        declared = link["assets"]
        assert declared and len(set(declared)) == len(declared), key
        assert all(slug in by_id for slug in declared), key
        assert not link.get("preview") or link["preview"] in declared, key
        assert all(slug in declared for slug in link.get("sequence", [])), key
        assert all(item["asset"] in declared for item in link.get("placements", [])), key
        assert not link.get("exercise_preview") or link.get("preview"), key

    counts = defaultdict(Counter)
    remaining = []
    for asset in inventory["assets"]:
        if asset["category"] != "objets":
            continue
        subjects = {inventory["exercises"][str(id)]["subject"] for id in asset["exercises"]}
        association = links.get(asset["id"], {})
        covered = bool(association.get("assets")) and association.get("complete", True)
        for subject in subjects:
            counts[subject]["total"] += 1
            counts[subject]["covered" if covered else "remaining"] += 1
        if not covered:
            remaining.append({"id": asset["id"], "label": asset["label"], "subjects": sorted(subjects)})

    return {"exercises": len(inventory["exercises"]),
            "categories": dict(Counter(row["category"] for row in inventory["assets"])),
            "coverage": counts, "remaining": remaining,
            "waves": dict(Counter(entry["wave"] for entry in entries)),
            "physical_files_per_wave": dict(Counter(path.parent.name for path in files)),
            "png_modes": dict(modes), "preserved_alpha_corners": sorted(corner_exceptions),
            "protected_sha256": len(baseline)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inventory", type=Path, default=Path("storage/svg_library/development/index.json"))
    parser.add_argument("--pack", type=Path, default=Path("vendor/meka_illustrations"))
    parser.add_argument("--baseline", type=Path, help="JSON mapping from paths relative to the project parent to SHA-256 digests")
    parser.add_argument("--require-full", action="store_true")
    args = parser.parse_args()

    baseline = {}
    if args.baseline:
        base = args.pack.resolve().parents[2]
        for name, checksum in read_json(args.baseline).items():
            path = (base / name).resolve()
            assert digest(path) == checksum, f"Fichier protégé modifié · {name}"
            baseline[path] = checksum
    result = audit(read_json(args.inventory), args.pack, baseline)
    print(json.dumps(result, ensure_ascii=False, indent=2))
    if args.require_full and result["remaining"]:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
