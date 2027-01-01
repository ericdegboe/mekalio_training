"""Keep CI wordings attached to the edition whose parameters were requested.

The seal covers authored content. It grants no permission to train or publish.
The old solvers still run on the vocabulary on which they were certified.
"""
from copy import deepcopy

from meka_v2_ci_sources import model_witness, publication


class Editions:
    def __init__(self, root, folder, code):
        self.root = root
        self.path = folder.relative_to(root).as_posix()
        self.code = code

    def source(self, file):
        return publication(self.root, self.path + "/" + file + ".json")

    def witness(self, file):
        return model_witness(self.root, self.path + "/" + file + ".json")

    def template(self, document):
        return next(t for t in document["templates"] if t["reference_id"] == self.code)

    def model(self):
        index = self.source("variants")
        models = index.get("models") or index["variants"]
        return next(m for m in models if m["reference_id"] == self.code)

    def edition(self, seed):
        model = self.model()
        if seed == model["reference_seed"]:
            return self.original()
        version = next((v for v in model["versions"] if seed == v["seed"]), None)
        return self.variant(version) if version else None

    def original(self):
        batch = self.source("v2_batch")
        item = next(i for i in batch["exercises"] if i["id"] == self.code)
        board = next((b for b in batch["supports"] if b["id"] == item["support"]), None)
        return item["public"], item["private"], board

    @staticmethod
    def variant(version):
        item = version["exercise"]
        step, = item["steps"]
        face = dict(situation=step["scene"], instruction=step["prompt"],
                    fields=item["interaction"]["fields"], data=step["data"])
        key = item["correction"]
        proof = dict(controls=key["controls"], steps=key["steps"],
                     answer=key["answer"], justification=key["explanation"])
        return face, proof, item["source"]["support"]

    def registered_cue(self, kind, text, identifier):
        scripts = self.source("autonomy")["scripts"]
        cue = next((s for s in scripts if s["kind"] == kind and s["text"] == text), None)
        if cue:
            return cue
        # An editorial change can keep a cue id but revise the spoken prompt.
        old = self.witness("autonomy")["scripts"]
        if not any(s["id"] == identifier and s["kind"] == kind and s["text"] == text for s in old):
            raise ValueError("Instruction non enregistrée")
        return next(s for s in scripts if s["id"] == identifier and s["kind"] == kind)

    def reading_card(self, seed):
        entries = self.source("review")["references"]
        ref = next(r for r in entries if r["reference_id"] == self.code)
        series = self.model()
        if series["reference_seed"] == seed:
            return next(c for c in self.source("public")["cards"] if c["blind_id"] == ref["blind_id"])
        return next((r for r in series["versions"] if r["seed"] == seed), None)


def field_shape(fields):
    return [{k: v for k, v in f.items() if k != "label"} for f in fields]


def check_key(witness, item):
    if witness["private"]["controls"] != item["private"]["controls"]:
        raise ValueError("La révision modifie la correction")
    if field_shape(witness["public"]["fields"]) != field_shape(item["public"]["fields"]):
        raise ValueError("La révision modifie le choix ou son ordre")


def apply_published_text(row, edition):
    """Only copy signed presentation. Bindings, probes and grade stay computed."""
    if not edition:
        return
    face, proof, board = edition
    item = row["exercise"]
    check_key(item, {"public": face, "private": proof})
    for key in ("situation", "instruction", "fields"):
        item["public"][key] = deepcopy(face[key])
    for key in ("steps", "answer", "justification"):
        item["private"][key] = deepcopy(proof[key])
    if board and board["type"] == "texte_partage":
        row["support"]["text"] = board["text"]


def math_model(edition, lexicon, unit):
    """The finite permutation was computed before editorial changes to the text."""
    from parametric.model import Template

    template = edition.template(edition.witness("templates"))
    pedagogy = edition.witness("pedagogy")
    link = next(x for x in pedagogy["exercises"] if x["exercise_id"] == edition.code)
    return Template(template, lexicon, edition.witness("v2_batch"), link, unit, pedagogy,
                    edition.witness("review")["local_reviews"])


def math_presentation(model, template, values, witness):
    """Re-evaluate the published expressions with the witnessed variable values."""
    from parametric.model import Template

    if model.spec == template:
        return witness
    # Final static captions belong to the printed edition. Keep the solver's
    # original vocabulary during interpolation, then restore the signed labels.
    declaration = deepcopy(template)
    labels = {}
    current = declaration["blueprint"]["public"]["fields"]
    for field, original in zip(current, model.body["public"]["fields"], strict=True):
        label = field["label"]
        if label != original["label"] and "{" not in label:
            labels[field["id"]] = label
            field["label"] = original["label"]
    active = Template(declaration, model.lexicon, model.batch, model.link, model.unit,
                      model.pedagogy, model.local_reviews)
    row = active.resolve(active.seed_for(values))
    for field in row["exercise"]["public"]["fields"]:
        if field["id"] in labels:
            field["label"] = labels[field["id"]]
    check_key(witness["exercise"], row["exercise"])
    if any(witness[key] != row[key] for key in ("proof", "probes")):
        raise ValueError("Sondes ou preuve incompatibles avec les valeurs")
    return row


def reading_scripts(edition, face, witness, lesson, row):
    """Use the published script for that exact cue, independently of its wording."""
    from runtime import autonomy

    binding, = autonomy(witness["unit_id"], lesson, [witness])["bindings"]
    if face.get("scenes") != binding.get("scenes"):
        raise ValueError("Divergence des scènes de lecture")
    public = row["exercise"]["public"]
    parameters = {p["id"]: p for p in public["data"]["parameters"]}
    cues = list(face["stimuli"])

    instruction = edition.registered_cue("instruction", face["script"], binding["script_id"])
    cues.append(instruction)
    if face["script"] != instruction["text"]:
        if public["instruction"] == face["script"]:
            public["instruction"] = instruction["text"]
        parameters["instruction_script"]["value"] = instruction["text"]
    for field, text in face.get("field_scripts", {}).items():
        cue = edition.registered_cue("field_instruction", text, binding["field_script_ids"][field])
        if cue["text"] != text:
            parameters["instruction_script_" + field]["value"] = cue["text"]
        cues.append(dict(cue, field_id=field))
    return cues


def critical_scripts(edition, row):
    """Reuse a published segment only for the exact published wording and role."""
    from reading import speech_ledger, spoken, task_text

    prefix = edition.code.lower().replace("-", "_")
    entries = edition.source("autonomy")["speech_passages"]["exercises"][edition.code]
    by_text = {(item["phase"], item["kind"], item["text"]): item for item in entries}
    scripts = []
    for index, segment in enumerate(task_text(row), 1):
        phase, kind, text = segment
        item = by_text.get((phase, kind, spoken(text)))
        if not item:
            item, = speech_ledger([segment], "CI", prefix)
        scripts.append(dict(item, id=f"{prefix}_{index:03}"))
    return scripts
