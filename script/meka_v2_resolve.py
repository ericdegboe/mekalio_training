"""Read-only adapters for the three sealed local 2C engines. JSON stdin/stdout."""
import json
import sys
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path


sys.dont_write_bytecode = True
from meka_v2_sources import asset, primary_manifest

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
import local

original = local.read
banks = request["banks"]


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
    if subject == "READ" and key.startswith("units/ci/"):
        return json.loads(asset(root, key, primary_manifest(root.name)[key]))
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


def maths(job, folder, template, batch, pedagogy):
    from parametric.model import Template, validate_lexicon
    from parametric.validation import inspect_instance
    from speech import passages
    lexicon = validate_lexicon(read(root / "lexicon.json"))
    link = next(x for x in pedagogy["exercises"] if x["exercise_id"] == job["code"])
    review = read(folder / "review.json")
    model = Template(template, lexicon, batch, link, job["unit"], pedagogy, review["local_reviews"])
    seed, values = choose(job, model.size, model.seed_for, model.bindings)
    row = model.resolve(seed)
    import reading as metrics
    original_groups = metrics.final_groups
    try:
        if job["unit"] == "M-CI-C01":
            # Long two-plate stories use the pilot's sense groups for both
            # validation and speech. Keep all language and length checks.
            from collections_ci import reading_groups
            metrics.final_groups = reading_groups
        inspect_instance(model, row)
        public = row["exercise"]["public"]
        scripts = passages([("scene", public["situation"]), ("instruction", public["instruction"]),
                            ("statement", public["situation"] + " " + public["instruction"])], "CI")
    finally:
        metrics.final_groups = original_groups
    return row, seed, values, scripts


def reading(job, folder, template, batch, pedagogy):
    from story import size, instance, unpack
    from audit import prepare, manuscript, training_probes
    from runtime import autonomy

    def bindings(seed):
        case, _, form, pos = unpack(template, seed)
        return dict(case=case, form=form, position=pos)

    def lookup(inputs):
        return next(i for i in range(size(template)) if bindings(i) == inputs)

    seed, values = choose(job, size(template), lookup, bindings)
    row = instance(job["unit"], template, seed, True)
    lesson = manuscript(job["unit"])
    check = prepare(template, row, lesson, True)
    probes = training_probes(check["js"]["task"])
    contract = autonomy(job["unit"], lesson, [row])
    binding, = contract["bindings"]
    registry = {s["id"]: s for s in contract["scripts"]}
    # Early CI bindings keep only stimulus references. The resolved cues carry the full specs.
    scripts = [*row["public"]["stimuli"], registry[binding["script_id"]]]
    scripts.extend(dict(registry[script_id], field_id=field)
                   for field, script_id in binding["field_script_ids"].items())
    scenes = row["public"].get("scenes")
    if scenes != binding.get("scenes"):
        raise ValueError("Divergence des scènes de lecture")
    return dict(exercise=row["item"], support=row["support"], probes=probes, scenes=scenes), seed, values, scripts


ct_models = {}


def critical(job, folder, template, batch, pedagogy):
    from reading import speech_ledger, task_text
    uid = job["unit"]
    if uid in ("CT-CI-A01", "CT-CI-A02", "CT-CI-C01", "CT-CI-C02", "CT-CI-O01"):
        import correctif_model as engine, correctif_checks as check
    elif uid == "CT-CI-I01":
        import ci_v2_model as engine, ci_v2_checks as check
    else:
        import ci_1b_model as engine, ci_1b_checks as check
    if uid not in ct_models:
        models = engine.load_models(uid, original(folder/"templates.json"))
        ct_models[uid] = {m.key: m for m in models}
    m = ct_models[uid][job["code"]]
    seed, values = choose(job, m.size, m.lookup, m.bindings)
    row = m.resolve(seed)
    check.check_row(row)
    row["pilot_variant"] = seed != m.ref_seed
    entries = task_text(row)
    scripts = speech_ledger(entries, "CI", job["code"].lower().replace("-", "_"))
    return row, seed, values, scripts


def resolve(job):
    if job["unit"].split("-")[1] != "CI":
        raise ValueError("Seul le CI est ouvert")
    units = root / ("units/ci" if subject == "READ" else "units")
    folder = units / job["unit"]
    if folder.resolve().parent != units or not folder.is_dir():
        raise ValueError("Unité hors catalogue")
    batch = read(folder / "v2_batch.json")
    pedagogy = read(folder / "pedagogy.json")
    source = next(t for t in read(folder / "templates.json")["templates"] if t["reference_id"] == job["code"])
    if source != job["template"]:
        raise ValueError("Modèle différent du témoin scellé")
    template = ordered(job["template"], source)
    engine = {"MATH": maths, "READ": reading, "CT": critical}[subject]
    row, seed, inputs, scripts = engine(job, folder, template, batch, pedagogy)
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
