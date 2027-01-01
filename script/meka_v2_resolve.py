"""Read-only adapters for the three sealed local 2C engines. JSON stdin/stdout."""
import json
import sys
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path
from copy import deepcopy


sys.dont_write_bytecode = True
from meka_v2_ci_sources import classification_models, load_math_reader, model_witness, publication
from meka_v2_ci_editions import (Editions, apply_published_text, check_key, critical_scripts,
                                 math_model, math_presentation, reading_scripts)
from meka_v2_sources import primary_manifest

request = json.load(sys.stdin)
subject = request["subject"]
name = {"MATH": "maths", "READ": "lecture", "CT": "critique"}[subject]
root = Path(__file__).resolve().parents[2] / "audit_documentaire_meka" / "etape_2" / ("catalogue_" + name)
if subject == "READ":
    # Keep the CI modules ahead of their live CP2 successors. local.py uses
    # its location to find the shared read-only data, one level above tools.
    tools = root / "tools"
    archive = tools / "prior_ci"
    sys.path[:0] = [str(archive), str(tools)]
    spec = spec_from_file_location("local", archive / "local.py")
    frozen = module_from_spec(spec)
    frozen.__file__ = str(tools / "local.py")
    sys.modules["local"] = frozen
    spec.loader.exec_module(frozen)
else:
    sys.path.insert(0, str(root / "tools"))
    if subject == "MATH":
        load_math_reader(root)
import local

original = local.read
banks = request["banks"]
original_banks = all(publication(root, k) == v for k, v in banks.items() if k in primary_manifest(root.name))


def ordered(values, source):
    # JSONB sorts keys. Some closed domains enumerate them in manuscript order.
    if isinstance(source, dict) and isinstance(values, dict):
        keys = list(source) + sorted(values.keys() - source.keys())
        return {k: ordered(values[k], source.get(k)) for k in keys if k in values}
    if isinstance(source, list) and isinstance(values, list):
        return [ordered(v, source[i] if i < len(source) else None) for i, v in enumerate(values)]
    return values


def read(path):
    key = (root / path).relative_to(root).as_posix()
    if subject == "READ" and key in primary_manifest(root.name):
        if key in banks and banks[key] != publication(root, key):
            return ordered(banks[key], publication(root, key))
        return model_witness(root, key)
    doc = original(path)
    return ordered(banks[key], doc) if key in banks else doc


# All modules imported below bind to this process-local input adapter.
local.read = read


def choose(job, size, lookup, bindings):
    seed = job["seed"] if "seed" in job else lookup(job["inputs"])
    if type(seed) is not int or not 0 <= seed < size:
        raise ValueError("Graine hors du domaine fini")
    values = bindings(seed)
    if "inputs" in job and local.canonical(values) != local.canonical(job["inputs"]):
        raise ValueError("Variables incompatibles")
    return seed, values


def maths(job, edition, template):
    from collections_ci import FAMILIES, reading_groups
    from parametric.model import validate_lexicon
    from parametric.validation import inspect_instance
    import reading as metrics
    from speech import passages

    lexicon = validate_lexicon(read(root / "lexicon.json"))
    model = math_model(edition, lexicon, job["unit"])
    seed, values = choose(job, model.size, model.seed_for, model.bindings)
    witness = model.resolve(seed)
    row = math_presentation(model, template, values, witness)
    original_groups = metrics.final_groups
    try:
        if model.family in FAMILIES:
            metrics.final_groups = reading_groups
        inspect_instance(model, witness)
        if original_banks:
            apply_published_text(row, edition.edition(seed))
        body = row["exercise"]["public"]
        scene, instruction = body["situation"], body["instruction"]
        scripts = passages([("scene", scene), ("instruction", instruction),
                            ("statement", scene + " " + instruction)], "CI")
    finally:
        metrics.final_groups = original_groups
    return row, seed, values, scripts


def reading(job, edition, template):
    from audit import prepare, manuscript, training_probes
    from story import size, instance, unpack

    def bindings(seed):
        case, _, form, pos = unpack(template, seed)
        return dict(case=case, form=form, position=pos)

    def lookup(inputs):
        return next(i for i in range(size(template)) if bindings(i) == inputs)

    unit = job["unit"]
    seed, values = choose(job, size(template), lookup, bindings)
    original_template = edition.template(edition.witness("templates"))
    witness = instance(unit, original_template, seed, True)
    lesson = manuscript(unit)
    check = prepare(original_template, witness, lesson, True)
    probes = training_probes(check["js"]["task"])
    current = instance(unit, template, seed, True)
    check_key(witness["item"], current["item"])
    row = dict(exercise=current["item"], support=current["support"], probes=probes)
    face = current["public"]
    if original_banks:
        apply_published_text(row, edition.edition(seed))
        card = edition.reading_card(seed)
        if card:
            face = card
            row["exercise"]["public"]["data"] = deepcopy(card["data"])
    row["scenes"] = face.get("scenes")
    return row, seed, values, reading_scripts(edition, face, witness, lesson, row)


ct_models = {}


def critical(job, edition, template):
    uid = job["unit"]
    if uid in ("CT-CI-A01", "CT-CI-A02", "CT-CI-C01", "CT-CI-C02", "CT-CI-O01"):
        import correctif_model as engine, correctif_checks as check
    elif uid == "CT-CI-I01":
        import ci_v2_model as engine, ci_v2_checks as check
    else:
        import ci_1b_model as engine, ci_1b_checks as check
    if uid not in ct_models:
        ct_models[uid] = dict(classification_models(engine, root, root / edition.path, uid))
    model, original_model = ct_models[uid][job["code"]]
    seed, values = choose(job, model.size, model.lookup, model.bindings)
    witness = original_model.resolve(seed)
    check.check_row(witness)
    row = model.resolve(seed)
    check_key(witness["exercise"], row["exercise"])
    if original_model.bindings(seed) != values or witness["probes"] != row["probes"]:
        raise ValueError("Variables ou sondes incompatibles avec la classification")
    if original_banks:
        apply_published_text(row, edition.edition(seed))
    row["pilot_variant"] = seed != model.ref_seed
    scripts = critical_scripts(edition, row)
    return row, seed, values, scripts


def resolve(job):
    if job["unit"].split("-")[1] != "CI":
        raise ValueError("Seul le CI est ouvert")
    units = root / ("units/ci" if subject == "READ" else "units")
    folder = units / job["unit"]
    if folder.resolve().parent != units or not folder.is_dir():
        raise ValueError("Unité hors catalogue")
    edition = Editions(root, folder, job["code"])
    batch = dict(edition.source("v2_batch"))
    source = edition.template(edition.source("templates"))
    if source != job["template"]:
        raise ValueError("Modèle différent du témoin scellé")
    template = ordered(job["template"], source)
    engine = {"MATH": maths, "READ": reading, "CT": critical}[subject]
    row, seed, inputs, scripts = engine(job, edition, template)
    item = row["exercise"]
    initial = next(e for e in batch["exercises"] if e["id"] == job["code"])
    item["origin"] = initial["origin"]
    if item["id"] != job["code"]:
        raise ValueError("Identité différente")
    batch.update(exercises=[item], supports=[row["support"]] if row.get("support") else [])
    if row.get("pilot_variant"):
        # The catalogue compiles each derived variant as a one-exercise batch.
        # The six original records keep their shared reference batch digest.
        batch.pop("sha256")
        batch["sha256"] = local.digest(local.canonical(batch))
    return dict(batch=batch, probes=row["probes"], seed=seed, inputs=inputs, scripts=scripts, scenes=row.get("scenes"))


try:
    results = []
    for job in request["jobs"]:
        results.append(resolve(job))
    json.dump(results, sys.stdout, ensure_ascii=False, allow_nan=False)
except (ValueError, KeyError, StopIteration, TypeError, IndexError, AssertionError) as error:
    raise SystemExit(f"{job['code'] if 'job' in globals() else subject} · {error or 'Affectation hors domaine'}")
