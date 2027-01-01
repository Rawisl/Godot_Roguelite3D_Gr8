"""Sets the project's patched web export template (tools/web/engine/) on the itch presets for one export.

    python tools/web/web_template.py apply <godot executable>   # fetch it once, set it on "Web PC" and "Web Mobile"
    python tools/web/web_template.py restore                    # put their template lines back

The template is not in git: it is an asset of a GitHub release, fetched once into .godot/web_template/ and checked
against SHA256 below. The environment variable WEB_TEMPLATE chooses another: "stock" for Godot's own template, or the
path of a template zip built by hand.

apply never stops an export. When the template cannot be had (no release, no network, another Godot version) it says
why and leaves the presets alone, so the builds come out with Godot's own template.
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
# The two lines apply changed, as they were.
BACKUP = CACHE / "template_lines.json"
NAMES = ("Web PC", "Web Mobile")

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


def template(godot: str) -> pathlib.Path | None:
    """The template to export with, None for Godot's own."""
    chosen = os.environ.get("WEB_TEMPLATE", "")
    if chosen == "stock":
        print("web template: Godot's own, as WEB_TEMPLATE asks")
        return None
    if chosen:
        path = pathlib.Path(chosen).resolve()
        if not path.is_file():
            sys.exit(f"web template: WEB_TEMPLATE is not a file: {chosen}")
        return path
    try:
        version = subprocess.run([godot, "--version"], capture_output=True, text=True, timeout=60).stdout.strip()
        if not version.startswith(GODOT_VERSION + "."):
            raise OSError(f"it is built for Godot {GODOT_VERSION}, this is {version or 'unknown'}")
        return fetch()
    except (OSError, subprocess.SubprocessError) as error:
        print(f"web template: NOT USED, {error}")
        print("web template: these builds use Godot's own template")
        return None


def set_templates(values: dict[str, str]) -> dict[str, str]:
    """Writes values (preset name -> release template) into export_presets.cfg, touching no other line, and returns
    what stood there."""
    names: dict[str, str] = {}
    section = ""
    were: dict[str, str] = {}
    lines = PRESETS.read_bytes().decode("utf-8").split("\n")
    for index, line in enumerate(lines):
        if found := re.match(r"\[preset\.(\d+)", line):
            section = found[1]
        elif found := re.match(r'name="(.*)"', line):
            names[section] = found[1]
        elif (found := re.match(r'custom_template/release="(.*)"(\r?)$', line)) and names.get(section) in values:
            were[names[section]] = found[1]
            lines[index] = f'custom_template/release="{values[names[section]]}"{found[2]}'
    if sorted(were) != sorted(values):
        sys.exit(f"web template: export_presets.cfg should hold the presets {', '.join(values)}, found {sorted(were)}")
    PRESETS.write_bytes("\n".join(lines).encode("utf-8"))
    return were


def restore() -> None:
    if BACKUP.exists():
        set_templates(json.loads(BACKUP.read_text(encoding="utf-8")))
        BACKUP.unlink()


def apply(godot: str) -> None:
    CACHE.mkdir(parents=True, exist_ok=True)
    # A run that was killed leaves the presets changed.
    restore()
    path = template(godot)
    if path is None:
        return
    were = set_templates(dict.fromkeys(NAMES, path.as_posix()))
    BACKUP.write_text(json.dumps(were), encoding="utf-8")
    print(f"web template: {path}")


if __name__ == "__main__":
    if sys.argv[1:] == ["restore"]:
        restore()
    elif len(sys.argv) == 3 and sys.argv[1] == "apply":
        apply(sys.argv[2])
    else:
        sys.exit(__doc__)
