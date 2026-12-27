"""Extract public drawing code from signed manuscripts. Compare by default, --write to regenerate."""
from argparse import ArgumentParser
from hashlib import sha256
import json
import re
from pathlib import Path
from zipfile import ZipFile

ADMIN = Path(__file__).resolve().parents[1]
SOURCE = ADMIN.parent / "audit_documentaire_meka/etape_2"
DEST = ADMIN / "app/javascript/meka_renderers/generated"
MATH_PIN = "b55ca521f9f8f0f23f4f909ff7e5996796586584cf7d6cda687a141e8fc7c38c"
CT_PIN = "759dc0bfd94d6a840e8dbdd86d9d9c03b0ae3e28062d6b1b841b95c59768fa02"
READ_PIN = "546c3f254bd36f734359f110ca6080f146f6168ac7839b196d845f16fe1e7d7c"
CT = "b2b59f969558efcc7779e9bc3bd26bf33b6c9d1c68d94d7f03f11eef0d7cd8cd"
READ6 = "7c809985035388a9ab16e71edcc5f1140262708955099dad963898e453ee4fd6"
READ7 = "f141ee1754205ac920026069d2042d679a3f316a562d67e6ad34c248da152c94"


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


def source(script, spans):
    lines = script.splitlines(keepends=True)
    return "\n".join(f"// L{first}–{last}\n" + "".join(lines[first-1:last]) for first,last in spans)


def section(html, tag):
    return html.split(f"<{tag}>", 1)[1].split(f"</{tag}>", 1)[0]


def math(html, refs):
    script = section(html, "script")
    data = json.loads(html.split('id="catalogue">', 1)[1].split("</script>", 1)[0])
    keys = ("task_tools", "operation_tools", "problem_tools", "problem_roles",
            "measure_tools", "measure_roles", "measure_descriptions", "weekday_order", "geometry_tools",
            "geometry_roles", "geometry_labels", "geometry_icons", "geometry_looks", "geometry_descriptions")
    model = json.dumps({k: data[k] for k in keys}, ensure_ascii=False, indent=2)
    # Only the public G03 point of view. Never serialize the demonstration.
    displays = {k: v["view"]["support"] for k,v in data["presentation"].items() if k.startswith("M-CI-")}
    originals = {row["id"]: row["view"]["support"]["rows"] for unit in data["units"]
                 for row in unit["cases"] if row["id"] in displays}
    engine = source(script, [
        (3, 4), (17, 17), (22, 35), (37, 38), (40, 42),
        (108, 1144), (1156, 1702), (1736, 2074), (2088, 2173),
        (2205, 2232), (2272, 2425), (2430, 2548),
    ])
    marks = source(script, [(2677, 2747)])
    click = source(script, [(2933, 2943)]) + "\nswitch(act){\n" + source(script, [(2956, 2965)]) + "\n}"
    def shared(name):
        asset = script.split("// BEGIN "+name.upper()+"\n",1)[1].split("// END "+name.upper(),1)[0]
        if sha256(asset.encode()).hexdigest() != refs["tools/view/" + name + ".js"]:
            raise ValueError("Dessin différent du lecteur · " + name)
        return asset
    collection = "\n".join(map(shared, ("collections","calculations","matching")))
    return (
        collection + "\nexport { collectionStage, collectionCard, collectionAction, selectCollection, matchingSetAnswer, matchingPiece }\n"
        "const model = " + model + "\n\n"
        "const displays = " + json.dumps(displays, ensure_ascii=False) + "\n"
        "export function mathEngine({view, autonomy, unitCode, exerciseCode, artworkOnly = false}, document) {\n"
        "const originalRows = " + json.dumps(originals, ensure_ascii=False) + "\n"
        "if (displays[exerciseCode] && JSON.stringify(view.support?.rows) === JSON.stringify(originalRows[exerciseCode])) "
        "view = {...view, support: displays[exerciseCode]}\n"
        "const unit = () => ({unit:{id:unitCode}, autonomy, cases: [{view}]})\n" + engine + "\n" +
        marks + "\n" + click + "})\n" +
        """
if (artworkOnly) return { littleArt, storyArt, mGlyphs, mGlyph, daySigns, gMarks, gStamp, shapes, icon }
const card = autonomy.support_layout.illustrations ? collectionCard(view,autonomy) : fromView(view)
if (autonomy.support_layout.illustrations) {
  return {
    collection: true,
    board: () => collectionStage(card, autonomy),
    sheet: () => collectionStage(card, autonomy, {static: true})
  }
}
return {
  task() { boards.length = 0; return pupil(view) },
  sheet(width, height) { return marks(view.support, 0, 0, width, height) },
  board() {
    boards.length = 0
    return board(card, view.tool === 'trace_pans' ? {pupil: true, mode: 'pictorial'} : {pupil: true})
  }
}
}
"""
    )


def pilot_assets():
    base = SOURCE / "catalogue_critique"
    refs = manifest("critique_ci_v2_1", CT_PIN)
    def join_assets(ext):
        names = ["tools/view/ci_" + wave + "." + ext for wave in ("v2", "1b")]
        return "\n".join(asset(base, name, refs[name]) for name in names)
    script, css = join_assets("js"), join_assets("css")
    if "@import" in css or "url(" in css:
        raise ValueError("Ressource externe dans les planches CI")
    return script + "\nexport { CiStory, CiWave }\nexport const storyCSS = " + json.dumps(css, ensure_ascii=False) + "\n"


def thinking(html):
    # Gallery primitives stay static. CI boards take precedence over them.
    script = section(html, "script")
    engine = source(script, [
        (4, 5), (10, 31), (39, 41), (48, 70), (85, 96), (105, 143),
        (196, 196), (197, 205), (349, 352), (365, 393), (400, 406),
        (412, 513), (523, 566), (595, 678), (687, 728), (751, 847),
    ])
    entry = "function shownBoard(b){"
    if engine.count(entry) != 1:
        raise ValueError("Point d’entrée CT absent")
    engine = engine.replace(entry, entry + "\n if(CiStory.kind(b))return CiStory.board(b); if(CiWave.kind(b))return CiWave.board(b);")
    return pilot_assets() + engine + "\nexport { shownBoard, piece, symbols, pict, ceObject, cpGift, icons, icon, ceTray, feature, cpBar }\n"


def reading():
    root = SOURCE / "catalogue_lecture/tools"
    refs = manifest("lecture_ci_ce1_polish", READ_PIN)
    meaning = asset(root.parent, "tools/meaning_studio.cjs", refs["tools/meaning_studio.cjs"])
    story = asset(root.parent, "tools/story_studio.cjs", refs["tools/story_studio.cjs"])
    return ("// meaning_studio.cjs\n" + source(meaning, [(5, 5), (11, 128)]) +
            "\nconst base = draw\n// story_studio.cjs\n" + source(story, [(7, 56)]) +
            "\nexport { draw, paint }\n")


def styles(html):
    # Keep the manuscript sheets private to the component's shadow tree.
    css = section(html, "style").split("/* Palette de relecture CP2.", 1)[0]
    if "@import" in css or "url(" in css:
        raise ValueError("Dépendance CSS externe")
    sheets = ""
    marker = "/* Collections illustrées"
    if marker in css:
        css, _, body = css.partition(marker)
        sheets = "export const collectionStyles = " + json.dumps(marker + body, ensure_ascii=False) + "\n"
    if "/* Le fond ivoire" in sheets:
        css += "\n" + body[body.index("/* Le fond ivoire"):]
    return sheets + "export default " + json.dumps(css, ensure_ascii=False) + "\n"


def generate():
    refs = manifest("maths_ci_v2_4", MATH_PIN)
    MATH = refs["index.html"]
    maths = asset(SOURCE / "catalogue_maths", "index.html", MATH)
    # Static primitives used by the gallery, independent of live higher grades.
    with ZipFile(ADMIN / "vendor/meka_v2/ct_ce2.zip") as archive:
        critique = pinned(archive.read("index.html"), CT)
    yield "math", "catalogue_maths/index.html", MATH, math(maths, refs)
    yield "math_style", "catalogue_maths/index.html", MATH, styles(maths)
    yield "thinking", "catalogue_critique/index.html", CT_PIN + " " + CT, thinking(critique)
    yield "thinking_style", "catalogue_critique/index.html", CT, styles(critique)
    yield "reading", "catalogue_lecture/tools/{meaning,story}_studio.cjs", READ6 + " " + READ7, reading()


def verify_embedded_readers():
    # The admin streams these readers directly. Check their manifest entries
    # and the public route-to-reference mapping without generating new art.
    source_code = (ADMIN / "app/services/meka_v2/sources.rb").read_text(encoding="utf8")
    pins = dict(re.findall(r'"(catalogue_[a-z0-9_]+)" => "([a-f0-9]{64})"', source_code))
    if len(pins) != 6:
        raise ValueError("Les six manifestes scellés sont requis")
    for group, pin in pins.items():
        folder = SOURCE / group
        pinned((folder / "SHA256SUMS").read_bytes(), pin)
        refs = manifest(group, pin)
        if group == "catalogue_lecture":
            previews = [name for name in refs if re.fullmatch(r"shared/[^/]+/previews/[^/]+\.svg", name)]
            for name in previews:
                asset(folder, name, refs[name])
            print(f"{group} · {len(previews)} aperçus SVG certifiés")
            continue

        critical = group == "catalogue_critique"
        name = "apercu.html" if critical else "index.html"
        reader = asset(folder, name, refs[name])
        data = json.loads(re.search(r'<script[^>]*type="application/json"[^>]*>(.*?)</script>', reader, re.S)[1])
        if critical:
            for renderer in ("cp2_v2.js", "cp2_v2.css", "upper.js", "upper.css", "ce.js", "ce2.js", "cm1.js", "cm2.js"):
                path = "tools/view/" + renderer
                asset(folder, path, refs[path])
            cases = {case["code"] for case in data["cases"]}
            lessons = {lesson["code"] for lesson in data["lessons"]}
            for path in refs:
                if not re.fullmatch(r"units/CT-(?!CI-)[^/]+/review\.json", path):
                    continue
                review = json.loads(asset(folder, path, refs[path]))
                code = review["unit_id"]
                course_path = f"units/{code}/course.json"
                course = json.loads(asset(folder, course_path, refs[course_path]))
                routes = {code + "-cours"}
                routes.update(f"{code}-palier-{i}" for i in range(1, len(course["steps"]) + 1))
                routes.update(f"{code}-exemple-{i}" for i in range(1, len(course["examples"]) + 1))
                if not routes <= lessons or not {task["blind_id"] for task in review["tasks"]} <= cases:
                    raise ValueError(f"Référence de Pensée critique absente du lecteur · {code}")
        else:
            for unit in data["units"]:
                code = unit["unit"]["id"]
                if code.startswith("M-CI-"):
                    continue
                path = f"units/{code}/templates.json"
                templates = json.loads(asset(folder, path, refs[path]))
                if [case["id"] for case in unit["cases"]] != [model["reference_id"] for model in templates["templates"]]:
                    raise ValueError(f"Ordre des références différent du lecteur · {code}")
        print(f"{group} · {name} et chemins du lecteur vérifiés")


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("--write", action="store_true")
    args = cli.parse_args()
    if args.write:
        DEST.mkdir(parents=True, exist_ok=True)
    for name, path, digest, body in generate():
        target = DEST / (name + ".js")
        code = ("// Generated by script/extract_meka_renderers.py. Do not edit here.\n" +
                f"// etape_2/{path}\n// SHA-256 {digest}\n" + body)
        if args.write and (not target.exists() or target.read_bytes() != code.encode("utf8")):
            target.write_text(code, encoding="utf8")
        if target.read_bytes() != code.encode("utf8"):
            raise SystemExit(f"Module différent de la source · {target.name}")
        print(f"{target.name} · {len(code.splitlines())} lignes · OK")
    verify_embedded_readers()
