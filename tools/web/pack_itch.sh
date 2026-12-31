#!/usr/bin/env bash
# Builds the itch.io upload: the "Web PC" and "Web Mobile" exports side by side under one entry page
# (export_templates/itch_index.html), which sends each player to the build of their device.
#
#   tools/web/pack_itch.sh <godot executable> [output folder]
#
# The output folder (default ../web_itch) gets pc/, mobile/, shared/ (what both builds have in
# common, tools/web/share_builds.py), index.html and web_itch.zip next
# to them; upload the zip as the HTML5 game, with index.html as its entry.
set -euo pipefail

GODOT="${1:?usage: pack_itch.sh <godot executable> [output folder]}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="${2:-$ROOT/../web_itch}"

mkdir -p "$OUT"
rm -rf "$OUT/pc" "$OUT/mobile" "$OUT/shared" "$OUT/index.html" "$OUT/web_itch.zip"
mkdir -p "$OUT/pc" "$OUT/mobile"

"$GODOT" --headless --path "$ROOT" --export-release "Web PC" "$OUT/pc/index.html"
# The phone build gets the large textures at half size (tools/web/mobile_textures.py); the import
# files go back as they were afterwards, even when the export fails.
restore_textures() {
	python "$ROOT/tools/web/mobile_textures.py" restore
	"$GODOT" --headless --path "$ROOT" --import > /dev/null 2>&1 || true
}
trap restore_textures EXIT
python "$ROOT/tools/web/mobile_textures.py" apply
"$GODOT" --headless --path "$ROOT" --import > /dev/null 2>&1
"$GODOT" --headless --path "$ROOT" --export-release "Web Mobile" "$OUT/mobile/index.html"
restore_textures
trap - EXIT
python "$ROOT/tools/web/patch_web_build.py" "$OUT/pc" "$OUT/mobile"
python "$ROOT/tools/web/share_builds.py" "$OUT"
cp "$ROOT/export_templates/itch_index.html" "$OUT/index.html"

# The entry page and the folders at the root of the zip. itch.io refuses more than 500 MB unpacked.
python - "$OUT" <<'PY'
import os, sys, zipfile
out = sys.argv[1]
with zipfile.ZipFile(os.path.join(out, "web_itch.zip"), "w", zipfile.ZIP_DEFLATED) as z:
    z.write(os.path.join(out, "index.html"), "index.html")
    for build in ("pc", "mobile", "shared"):
        for name in sorted(os.listdir(os.path.join(out, build))):
            z.write(os.path.join(out, build, name), f"{build}/{name}")
    size = sum(entry.file_size for entry in z.infolist()) / 1e6
print(f"unpacked: {size:.0f} MB of the 500 MB itch.io takes")
if size > 500:
    sys.exit("too large for itch.io: make the builds smaller")
PY
echo "itch upload: $OUT/web_itch.zip"
