#!/usr/bin/env python3
"""
CLI de synchronisation hybride Mekalio Lab (Local Mac/Colab <-> Rails API).
Aucune dépendance externe (stdlib Python uniquement).

Exemples :
  python3 scripts/sync_local.py push --url http://127.0.0.1:3000 --token "$(cat tmp/dev_api_token.txt)" --file bundle.json --dry-run
  python3 scripts/sync_local.py push --url http://127.0.0.1:3000 --token "$(cat tmp/dev_api_token.txt)" --file bundle.json
  python3 scripts/sync_local.py pull-reviews --url http://127.0.0.1:3000 --token "$(cat tmp/dev_api_token.txt)" --out reviews.json
"""

import argparse
import json
import pathlib
import sys
import urllib.error
import urllib.parse
import urllib.request


def cmd_push(args: argparse.Namespace) -> int:
    path = pathlib.Path(args.file)
    if not path.exists():
        print(f"Erreur : fichier introuvable : {path}", file=sys.stderr)
        return 1

    raw = path.read_text(encoding="utf-8")
    payload = json.loads(raw)

    if args.dry_run:
        summary = {
            "bundle_name": payload.get("bundle_name"),
            "notion_code": payload.get("notion_code", "N01"),
            **{section: len(payload.get(section, [])) for section in (
                "exercises", "exercise_versions", "simulated_dialogues", "datasets",
                "training_examples", "training_runs", "model_versions", "predictions",
                "blind_duels", "blind_duel_items",
            )},
        }
        print("[DRY-RUN] Aucun appel réseau effectué. Aperçu du bundle :")
        print(json.dumps(summary, indent=2, ensure_ascii=False))
        return 0

    url = args.url.rstrip("/") + "/api/v1/sync/import"
    req = urllib.request.Request(
        url,
        data=raw.encode("utf-8"),
        method="POST",
        headers={
            "Authorization": f"Bearer {args.token.strip()}",
            "Content-Type": "application/json",
            "Accept": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            body = json.loads(resp.read().decode("utf-8"))
            print(json.dumps(body, indent=2, ensure_ascii=False))
            return 0
    except urllib.error.HTTPError as e:
        print(f"HTTP {e.code}: {e.read().decode('utf-8', errors='replace')}", file=sys.stderr)
        return 2


def cmd_pull_reviews(args: argparse.Namespace) -> int:
    params = {}
    if args.review_type:
        params["review_type"] = args.review_type
    if args.only_unexported:
        params["only_unexported"] = "true"

    qs = ("?" + urllib.parse.urlencode(params)) if params else ""
    url = args.url.rstrip("/") + "/api/v1/sync/export_reviews" + qs

    if args.dry_run:
        print(f"[DRY-RUN] GET {url}")
        return 0

    req = urllib.request.Request(
        url,
        method="GET",
        headers={
            "Authorization": f"Bearer {args.token.strip()}",
            "Accept": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            body = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        print(f"HTTP {e.code}: {e.read().decode('utf-8', errors='replace')}", file=sys.stderr)
        return 2

    out_text = json.dumps(body, indent=2, ensure_ascii=False)
    if args.out:
        pathlib.Path(args.out).write_text(out_text + "\n", encoding="utf-8")
        print(f"Exporté {body.get('count', 0)} avis vers {args.out}")
    else:
        print(out_text)
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="CLI Sync Mekalio Lab")
    sub = parser.add_subparsers(dest="command", required=True)

    p_push = sub.add_parser("push", help="Envoyer un bundle JSON local vers Rails")
    p_push.add_argument("--url", default="http://127.0.0.1:3000")
    p_push.add_argument("--token", required=True)
    p_push.add_argument("--file", required=True)
    p_push.add_argument("--dry-run", action="store_true")
    p_push.set_defaults(func=cmd_push)

    p_pull = sub.add_parser("pull-reviews", help="Télécharger les avis enseignants validés en JSON")
    p_pull.add_argument("--url", default="http://127.0.0.1:3000")
    p_pull.add_argument("--token", required=True)
    p_pull.add_argument("--review-type", choices=["exercise_review", "spontaneous_help", "blind_duel"])
    p_pull.add_argument("--only-unexported", action="store_true")
    p_pull.add_argument("--out")
    p_pull.add_argument("--dry-run", action="store_true")
    p_pull.set_defaults(func=cmd_pull_reviews)

    args = parser.parse_args()
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
