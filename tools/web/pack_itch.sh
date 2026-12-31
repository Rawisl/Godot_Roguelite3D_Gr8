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
# First asks how many shaders each build lets the browser compile at once (tools/web/lazy_shaders.js). PC_SHADERS and
# PHONE_SHADERS answer ahead of time; with no one to ask, the number in lazy_shaders.js stays.
set -euo pipefail

GODOT="${1:?usage: pack_itch.sh <godot executable> [output folder]}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="${2:-$ROOT/../web_itch}"

# Prints the number to use: the one given, else what is typed, else the default.
shaders_at_once() {
	local number="$2"
	while [[ ! "$number" =~ ^[1-9][0-9]?$ ]] || ((number > 64)); do
		if [[ -n "$number" ]]; then
			echo "Hãy nhập một số từ 1 đến 64." >&2
		fi
		if [[ ! -t 0 ]]; then
			[[ -z "$number" ]] || exit 1
			number="$DEFAULT_SHADERS"
			break
		fi
		read -r -p "Số shader dựng cùng lúc cho $1 (1-64, Enter = $DEFAULT_SHADERS): " number
		number="${number//[[:space:]]/}"
		number="${number:-$DEFAULT_SHADERS}"
	done
	echo "$number"
}
DEFAULT_SHADERS="$(sed -n 's/.*const MOST_AT_ONCE = \([0-9]*\);.*/\1/p' "$ROOT/tools/web/lazy_shaders.js")"
PC_SHADERS="$(shaders_at_once "bản PC" "${PC_SHADERS:-}")"
PHONE_SHADERS="$(shaders_at_once "bản điện thoại" "${PHONE_SHADERS:-}")"
echo "Shader dựng cùng lúc: PC $PC_SHADERS, điện thoại $PHONE_SHADERS"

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
python "$ROOT/tools/web/patch_web_build.py" "--shaders-at-once=$PC_SHADERS" "$OUT/pc"
python "$ROOT/tools/web/patch_web_build.py" "--shaders-at-once=$PHONE_SHADERS" "$OUT/mobile"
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
