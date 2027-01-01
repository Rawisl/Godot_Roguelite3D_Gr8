#!/usr/bin/env bash
# Builds the itch.io upload: the "Web PC" and "Web Mobile" exports side by side under one entry page
# (export_templates/itch_index.html), which sends each player to the build of their device.
#
#   tools/web/pack_itch.sh <godot executable> [output folder]
#
# The output folder (default ../web_itch) gets pc/, mobile/, shared/ (what both builds have in
# common, tools/web/share_builds.py), index.html and web_itch.zip next
# to them; upload the zip as the HTML5 game, with index.html as its entry.
#
# First asks how many shaders each build lets the browser compile at once (tools/web/lazy_shaders.js), behind a loading
# screen and while the player is in the menu or a fight. PC_SHADERS, PC_SHADERS_IN_USE, PHONE_SHADERS and
# PHONE_SHADERS_IN_USE answer ahead of time; with no one to ask, the numbers in lazy_shaders.js stay.
#
# Both builds use the project's patched web template, fetched by tools/web/web_template.py (which see, also for
# WEB_TEMPLATE=stock and a template built by hand).
set -euo pipefail

GODOT="${1:?usage: pack_itch.sh <godot executable> [output folder]}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="${2:-$ROOT/../web_itch}"
# The most pixels to a point of the page the phone build draws (patch_web_build.py).
PHONE_PIXEL_RATIO="${PHONE_PIXEL_RATIO:-2}"

# shaders_at_once <what for> <name in lazy_shaders.js> <number given>: prints the number to use, the one given, else what is
# typed, else the one in lazy_shaders.js.
shaders_at_once() {
	local number="$3" default
	default="$(sed -n "s/.*const $2 = \([0-9]*\);.*/\1/p" "$ROOT/tools/web/lazy_shaders.js")"
	while [[ ! "$number" =~ ^[1-9][0-9]?$ ]] || ((number > 64)); do
		if [[ -n "$number" ]]; then
			echo "Hãy nhập một số từ 1 đến 64." >&2
		fi
		if [[ ! -t 0 ]]; then
			[[ -z "$number" ]] || exit 1
			number="$default"
			break
		fi
		read -r -p "$1 (1-64, Enter = $default): " number
		number="${number//[[:space:]]/}"
		number="${number:-$default}"
	done
	echo "$number"
}
if [[ -t 0 ]]; then
	echo "Số shader trình duyệt dựng cùng lúc:"
fi
PC_SHADERS="$(shaders_at_once "  PC, ở màn loading" MOST_AT_ONCE "${PC_SHADERS:-}")"
PC_SHADERS_IN_USE="$(shaders_at_once "  PC, ngoài màn loading (menu, trong trận)" MOST_IN_USE "${PC_SHADERS_IN_USE:-}")"
PHONE_SHADERS="$(shaders_at_once "  Điện thoại, ở màn loading" MOST_AT_ONCE "${PHONE_SHADERS:-}")"
PHONE_SHADERS_IN_USE="$(shaders_at_once "  Điện thoại, ngoài màn loading (menu, trong trận)" MOST_IN_USE "${PHONE_SHADERS_IN_USE:-}")"
echo "Shader dựng cùng lúc (màn loading / ngoài): PC $PC_SHADERS / $PC_SHADERS_IN_USE, điện thoại $PHONE_SHADERS / $PHONE_SHADERS_IN_USE"

mkdir -p "$OUT"
rm -rf "$OUT/pc" "$OUT/mobile" "$OUT/shared" "$OUT/index.html" "$OUT/web_itch.zip"
mkdir -p "$OUT/pc" "$OUT/mobile"

# A fresh clone has nothing imported yet.
echo "Import project..."
"$GODOT" --headless --path "$ROOT" --import > /dev/null 2>&1 || true
# export_presets.cfg goes back as it was, even when the export fails.
restore_template() {
	python "$ROOT/tools/web/web_template.py" restore
}
trap restore_template EXIT
python "$ROOT/tools/web/web_template.py" apply "$GODOT"
"$GODOT" --headless --path "$ROOT" --export-release "Web PC" "$OUT/pc/index.html"
# The phone build gets the large textures at half size and lossy 2D art (tools/web/mobile_textures.py); the import
# files go back as they were afterwards, even when the export fails.
restore_textures() {
	python "$ROOT/tools/web/mobile_textures.py" restore
	"$GODOT" --headless --path "$ROOT" --import > /dev/null 2>&1 || true
}
trap 'restore_textures; restore_template' EXIT
python "$ROOT/tools/web/mobile_textures.py" apply
"$GODOT" --headless --path "$ROOT" --import > /dev/null 2>&1
"$GODOT" --headless --path "$ROOT" --export-release "Web Mobile" "$OUT/mobile/index.html"
restore_textures
restore_template
trap - EXIT
python "$ROOT/tools/web/patch_web_build.py" "--shaders-at-once=$PC_SHADERS" "--shaders-in-use=$PC_SHADERS_IN_USE" "$OUT/pc"
python "$ROOT/tools/web/patch_web_build.py" "--shaders-at-once=$PHONE_SHADERS" "--shaders-in-use=$PHONE_SHADERS_IN_USE" "--max-pixel-ratio=$PHONE_PIXEL_RATIO" "$OUT/mobile"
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
if grep -q godotShadersSync "$OUT/pc/index.js"; then
	echo "engine: patched template"
else
	echo "engine: Godot's own template (see the 'web template' lines above)"
fi
echo "itch upload: $OUT/web_itch.zip"
