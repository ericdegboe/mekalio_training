"""Read-only edition bindings for the local CI editor, independent of SFT."""
from functools import lru_cache
import json
from importlib.util import module_from_spec, spec_from_file_location
import sys

from meka_v2_sources import primary_manifest, pinned


def signed_text(root, key):
    path = root / key
    if path.resolve() != path or not path.is_relative_to(root):
        raise ValueError("Source hors du catalogue")
    return pinned(path.read_bytes(), primary_manifest(root.name)[key])


@lru_cache(maxsize=48)
def publication(root, key):
    """Return a read-only, pinned document for the lifetime of this invocation."""
    return json.loads(signed_text(root, key))


def model_witness(root, key):
    """The historical course validator expects the terms it signed before D."""
    previous = "compatibility/coeur_609_d/" + key
    path = previous if previous in primary_manifest(root.name) else key
    return publication(root, path)


def load_math_reader(root):
    """Supply the additional archival path to the pinned CP2-1 reader.

    Only the location of a historical witness changes. The reader still
    validates every byte against CP21_ROWS before returning any path.
    The catalogue on disk and the working CI templates remain untouched.
    """
    path = root / "tools/local.py"
    source = signed_text(root, "tools/local.py")
    location = '    witness = safe(ROOT/"compatibility/coeur_609_b"/name)'
    if source.count(location) != 1:
        raise ValueError("Version inconnue du lecteur mathématique")
    fallback = '\n    if not witness.is_file():\n        witness = safe(ROOT/"compatibility/coeur_609_d"/name)'
    source = source.replace(location, location + fallback)
    spec = spec_from_file_location("local", path)
    module = module_from_spec(spec)
    sys.modules["local"] = module
    exec(compile(source, str(path), "exec"), vars(module))


def classification_models(engine, root, folder, unit):
    key = (folder / "templates.json").relative_to(root).as_posix()
    original = model_witness(root, key)
    checked = {model.key: model for model in engine.load_models(unit, original)}
    active = publication(root, key)
    # Only the wording in the public blueprint may have changed. Preserve
    # identity, order, variable domains and constraints of every model.
    for position, (old, current) in enumerate(zip(original["templates"], active["templates"], strict=True), 1):
        if old | {"blueprint": current["blueprint"]} != current:
            raise ValueError("Domaine des variables modifié")
        model = engine.Model(unit, position, current)
        yield model.key, (model, checked[model.key])
