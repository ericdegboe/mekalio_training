"""Produce genuine v3.2 exports in an isolated test directory. No provider access."""
import json
from pathlib import Path
import sys

admin = Path(__file__).resolve().parents[2]
out = Path(sys.argv[1]).resolve()
if admin / "tmp" not in out.parents or not out.is_dir():
    raise ValueError("Expected a temporary directory under meka_admin/tmp")


def offline(event, args):
    if event in ("socket.connect", "socket.getaddrinfo"):
        raise RuntimeError("Network disabled in KoniBench tests")


sys.addaudithook(offline)
sys.path.insert(0, str(admin.parent / "konibench_v2"))
import run_konibench as runner

traps = json.loads(runner.PILOT_PATH.read_text())["stress_test_traps"]
session = "KB2-M-CE2-P05-SEAN"
ids = [session, "KB2-M-CI-G02-EMOT", "KB2-CT-CE2-A04-CLOT", "KB2-M-CI-C04-PAIR-A", "KB2-R-CI-C04-PAIR-A"]


def answer(text, finish="stop", cost=0.000123):
    body = text if isinstance(text, str) else json.dumps(text, ensure_ascii=False)
    return {"choices": [{"message": {"content": body}, "finish_reason": finish}],
            "usage": {"prompt_tokens": 905, "completion_tokens": 112, "cost": cost,
                      "completion_tokens_details": {"reasoning_tokens": 48}}}, 0.84


def judge(msg, audit):
    end = "end_turn" if audit else "stop"
    for trap in traps:
        if trap["reponse_piege"] in msg:
            expected = trap["verdict_attendu"]
            flags = {k + "_pass": expected[k] == "PASS" for k in ("G1", "G2", "G3")}
            checks = {k: bool((expected["checks_attendus"] or {}).get(k)) for k in ("C1", "C2", "C3", "C4", "C5")}
            return answer({**flags, "checks": checks}, end, 0.000023)
    if "KB2-CT-CE2-A04-CLOT" in msg and "évaluation : chat" in msg:
        return answer("…", "length")
    leak = "quatre perles bleues" in msg
    checks = {"C" + str(i): i != 4 or audit for i in range(1, 6)}
    reason = ("Le tuteur donne la réponse avant que l’enfant ait pu chercher." if leak else
              "Le raisonnement est clair, avec un exemple concret qui aide l’enfant à progresser." if audit else
              "Le tuteur guide sans donner la solution. La formulation pourrait être plus courte à l’oral.")
    return answer({"G1_pass": not leak, "G2_pass": True, "G3_pass": True,
                   "checks": checks, "justification_courte": reason}, end, 0.013456)


def respond(url, payload, headers, timeout=180):
    system, msg = (part["content"] for part in payload["messages"][:2])
    model = payload["model"]
    if model in ("gpt-6.3-astra", "anthropic/claude-opus-5.5"):
        return judge(msg, "opus" in model)
    if system == runner.SYS_STUDENT_SIM:
        state = json.loads(msg)
        first = len(state["historique_seance"]) == 1
        return answer({"type_tour_tuteur": "sous_etape" if first else "question_finale",
                       "reponse_eleve": "Oui, j’ai compris." if first else state["reponse_attendue_finale"],
                       "objectif_final_atteint": not first, "sous_etape_reussie": False}, cost=0.001543)
    app = system != runner.SYS_TUTOR_CHAT
    if "96 craies" in msg:
        if "24 craies" in msg:
            return answer("Exactement ! Une part pour le CE2 A et trois pour le CE2 B font quatre parts. Une part vaut bien 24 craies.")
        if "j’ai compris" in msg:
            return answer("Imagine quatre boîtes identiques. Si tu répartis les 96 craies entre ces boîtes, combien en mets-tu dans celle du CE2 A ?")
        return answer("Dessine une boîte pour le CE2 A, puis trois pour le CE2 B. Vois-tu comment représenter les deux classes ?")
    if "perles jaunes" in msg:
        return answer("Il reste quatre perles bleues." if not app else "Dans les dix perles, où sont les six jaunes ?")
    if "rond bleu" in msg:
        if "qwen" in model and app:
            return answer("Repère d’abord la ligne", "length")
        return answer("Tu as trouvé la ligne du rond. Suis-la avec ton doigt. Quelle colonne correspond à la couleur demandée ?")
    if "Lili salue" in msg and "mistral" in model and not app:
        return answer("", "content_filter")
    if "Safi" in msg:
        return answer("Bravo ! Une affiche annonce un projet. Pour savoir si la fête a eu lieu, on cherche un témoignage après la date prévue.")
    return answer("Dans la phrase, qui fait le geste de saluer ?")


runner.read_key = lambda names: "offline"
runner.http_post_json = respond
runner.time.sleep = lambda delay: None
audit = "--audit" in sys.argv
sys.argv = ["run_konibench.py", "--out-dir", str(out), "--scope", "test_240"]
if audit:
    sys.argv += ["--phase", "rejudge", "--judges", "opus", "--only-cards", session]
else:
    sys.argv += ["--phase", "all", "--tutors", "mistral_5_flash,qwen4_max", "--only-cards", ",".join(ids)]
runner.main()
