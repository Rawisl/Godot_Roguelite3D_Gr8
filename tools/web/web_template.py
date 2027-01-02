"""Sets the engine of the itch presets for one export: one thread, or several (tools/web/pack_itch.sh).

    python tools/web/web_template.py apply <godot executable> single|multi   # set it on "Web PC" and "Web Mobile"
    python tools/web/web_template.py check single|multi <build folder>...    # stop when a build has the other engine
    python tools/web/web_template.py restore                                 # put the lines of the presets back

single: Godot's own template without threads. It runs on any page.
multi: the project's patched template (tools/web/engine/), which was built with threads. Its page has to be isolated
(the COOP and COEP headers, "SharedArrayBuffer support" on itch.io), else the page shows an error and the game does not start.

The patched template is not in git: it is an asset of a GitHub release, fetched once into .godot/web_template/ and checked
against SHA256 below. The environment variable WEB_TEMPLATE chooses another for either kind: "stock" for Godot's own
template, or the path of a template zip built by hand.

apply never stops an export. When the patched template cannot be had (no release, no network, another Godot version) it
says why, and the builds come out with Godot's own template with threads.
"""
import hashlib
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[2]
PRESETS = ROOT / "export_presets.cfg"
CACHE = ROOT / ".godot" / "web_template"
# The lines apply changed, as they were.
BACKUP = CACHE / "template_lines.json"
NAMES = ("Web PC", "Web Mobile")
# Kind of engine -> the thread support of the presets.
KINDS = {"single": "false", "multi": "true"}
RELEASE_LINE = "custom_template/release"
THREADS_LINE = "variant/thread_support"

# A rebuilt template gets a new release tag and its own hash (tools/web/engine/README.md).
GODOT_VERSION = "4.7.2"
RELEASE = "web-template-4.7.2-1"
FILE = "godot-4.7.2-web-template.zip"
SHA256 = "5aed057dda95608cd5cc9e08e501a5f2b32663da75a44ef01976ff764da9c42e"
URL = f"https://github.com/Rawisl/Godot_Roguelite3D_Gr8/releases/download/{RELEASE}/{FILE}"


def sha256(path: pathlib.Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def fetch() -> pathlib.Path:
    """The released template, downloaded once."""
    kept = CACHE / f"{SHA256[:12]}.zip"
    if kept.exists() and sha256(kept) == SHA256:
        return kept
    url = os.environ.get("WEB_TEMPLATE_URL", URL)
    print(f"web template: downloading {url}")
    part = kept.with_suffix(".part")
    with urllib.request.urlopen(url, timeout=60) as response, part.open("wb") as file:
        shutil.copyfileobj(response, file)
    if sha256(part) != SHA256:
        part.unlink()
        raise OSError("the downloaded file does not have the expected SHA-256")
    part.replace(kept)
    return kept


def template(godot: str, kind: str) -> pathlib.Path | None:
    """The template to export with, None for Godot's own."""
    chosen = os.environ.get("WEB_TEMPLATE", "")
    if chosen and chosen != "stock":
        path = pathlib.Path(chosen).resolve()
        if not path.is_file():
            sys.exit(f"web template: WEB_TEMPLATE is not a file: {chosen}")
        return path
    if chosen == "stock" or kind == "single":
        print("web template: Godot's own" + (", as WEB_TEMPLATE asks" if chosen else ""))
        return None
    try:
        version = subprocess.run([godot, "--version"], capture_output=True, text=True, timeout=60).stdout.strip()
        if not version.startswith(GODOT_VERSION + "."):
            raise OSError(f"it is built for Godot {GODOT_VERSION}, this is {version or 'unknown'}")
        return fetch()
    except (OSError, subprocess.SubprocessError) as error:
        print(f"web template: NOT USED, {error}")
        print("web template: these builds use Godot's own template")
        return None


def set_lines(values: dict[str, dict[str, str]]) -> dict[str, dict[str, str]]:
    """Writes values (preset name -> key -> value as it stands in the file) into export_presets.cfg, touching no other
    line, and returns what stood there."""
    names: dict[str, str] = {}
    section = ""
    were: dict[str, dict[str, str]] = {}
    lines = PRESETS.read_bytes().decode("utf-8").split("\n")
    for index, line in enumerate(lines):
        if found := re.match(r"\[preset\.(\d+)", line):
            section = found[1]
        elif found := re.match(r'name="(.*)"', line):
            names[section] = found[1]
        elif (found := re.match(r"([\w/]+)=(.*?)(\r?)$", line)) and found[1] in values.get(names.get(section, ""), {}):
            were.setdefault(names[section], {})[found[1]] = found[2]
            lines[index] = f"{found[1]}={values[names[section]][found[1]]}{found[3]}"
    wanted = {name: sorted(keys) for name, keys in values.items()}
    if {name: sorted(keys) for name, keys in were.items()} != wanted:
        sys.exit(f"web template: export_presets.cfg should hold {wanted}, found {were}")
    PRESETS.write_bytes("\n".join(lines).encode("utf-8"))
    return were


def restore() -> None:
    if BACKUP.exists():
        kept = json.loads(BACKUP.read_text(encoding="utf-8"))
        # A run killed before the threads were set here left the bare template.
        set_lines({name: lines if isinstance(lines, dict) else {RELEASE_LINE: f'"{lines}"'} for name, lines in kept.items()})
        BACKUP.unlink()


def apply(godot: str, kind: str) -> None:
    CACHE.mkdir(parents=True, exist_ok=True)
    # A run that was killed leaves the presets changed.
    restore()
    path = template(godot, kind)
    lines = {THREADS_LINE: KINDS[kind]}
    if path is not None:
        lines[RELEASE_LINE] = f'"{path.as_posix()}"'
        print(f"web template: {path}")
    BACKUP.write_text(json.dumps(set_lines({name: lines for name in NAMES})), encoding="utf-8")


def check(kind: str, folders: list[str]) -> None:
    """Only the page code of an engine built with threads holds PThread."""
    for folder in folders:
        found = "multi" if "PThread" in (pathlib.Path(folder) / "index.js").read_text(encoding="utf-8") else "single"
        if found != kind:
            sys.exit(f"web template: {folder} has the {found} thread engine, not the {kind} thread one")
    print(f"web template: {kind} thread engine in {', '.join(folders)}")


if __name__ == "__main__":
    args = sys.argv[1:]
    if args == ["restore"]:
        restore()
    elif len(args) == 3 and args[0] == "apply" and args[2] in KINDS:
        apply(args[1], args[2])
    elif len(args) > 2 and args[0] == "check" and args[1] in KINDS:
        check(args[1], args[2:])
    else:
        sys.exit(__doc__)
