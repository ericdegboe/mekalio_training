"""Resolve the exact primary catalogue edition used by Rails, including archived data."""
from functools import cache
from hashlib import sha256
from pathlib import Path
import re

ADMIN = Path(__file__).resolve().parents[1]
SOURCE = ADMIN.parent / "audit_documentaire_meka/etape_2"


def pinned(data, digest):
    if sha256(data).hexdigest() != digest:
        raise ValueError("Source de rendu différente de la version validée")
    return data.decode("utf8")


def manifest(filename, pin):
    raw = (ADMIN / "vendor/meka_v2" / (filename + ".sha256")).read_bytes()
    return {line[66:]: line[:64] for line in pinned(raw, pin).splitlines()}


def asset(base, name, digest):
    for folder in (None, "compatibility", "waves"):
        paths = [base / name] if folder is None else (base / folder).rglob(Path(name).name)
        for path in paths:
            if path.is_file() and path.resolve().is_relative_to(base.resolve()):
                raw = path.read_bytes()
                if sha256(raw).hexdigest() == digest:
                    return raw.decode("utf8")
    raise ValueError("Ressource scellée introuvable · " + name)


@cache
def primary_pins():
    source_code = (ADMIN / "app/services/meka_v2/sources.rb").read_text(encoding="utf8")
    pins = dict(re.findall(r'"(catalogue_[a-z0-9_]+)" => "([a-f0-9]{64})"', source_code))
    if len(pins) != 6:
        raise ValueError("Les six manifestes scellés sont requis")
    return pins


@cache
def primary_manifest(group):
    pin = primary_pins()[group]
    pinned((SOURCE / group / "SHA256SUMS").read_bytes(), pin)
    return manifest(group, pin)
