"""Read the CE2 tools without extracting them or importing the live CM1 tools."""
from hashlib import sha256
from importlib.util import module_from_spec
import json
from pathlib import Path
import sys
from zipfile import ZipFile
from zipimport import zipimporter


ARCHIVE = Path(__file__).resolve().parents[1] / "vendor/meka_v2/ct_ce2.zip"
DIGEST = "09391309d027348767b9a1b5ccacb4e32efcab38842268a1f6986f6bad0c3d79"


def check_archive():
    if sha256(ARCHIVE.read_bytes()).hexdigest() != DIGEST:
        raise ValueError("Archive des outils CE2 modifiée")


def load_tools(root):
    check_archive()
    tools = str(ARCHIVE / "tools")
    sys.path.insert(0, tools)
    spec = zipimporter(tools).find_spec("local")
    local = module_from_spec(spec)
    # Only the resource root is external. The code comes from the ZIP.
    local.__file__ = str(root / "tools/local.py")
    sys.modules["local"] = local
    spec.loader.exec_module(local)


if __name__ == "__main__":
    check_archive()
    with ZipFile(ARCHIVE) as z:
        if len(z.namelist()) != len(set(z.namelist())):
            raise ValueError("Entrées CE2 en double")
        json.dump({name: sha256(z.read(name)).hexdigest() for name in z.namelist()}, sys.stdout)
