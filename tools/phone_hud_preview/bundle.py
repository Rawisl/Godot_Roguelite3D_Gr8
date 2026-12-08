"""Bundle a single-threaded Godot 4.7.2 Web export (index.*) into one portable HTML file."""
import argparse
import base64
import gzip
import json
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("web_export", type=Path, help="Directory containing index.js and index.wasm")
parser.add_argument("output", type=Path)
parser.add_argument("--pack", type=Path, help="Project PCK from the same engine version")
args = parser.parse_args()

runtime = args.web_export
pack = args.pack or runtime / "index.pck"
wasm = runtime / "index.wasm"
project = Path(__file__).resolve().parents[2]


def data_url(file, mime):
    return "data:" + mime + ";base64," + base64.b64encode(file.read_bytes()).decode("ascii")


# Adapt only Godot's own asset loader. Game HTTP requests still use the browser normally.
engine = (runtime / "index.js").read_text("utf-8")
fetch_call = "return fetch(file).then"
if engine.count(fetch_call) != 1:
    raise ValueError("Unrecognized Godot Web loader")
engine = engine.replace(fetch_call, "return embeddedResource(file).then")
# A local file has no service-worker registration. An offline bundle has no PWA update.
engine = engine.replace('if("serviceWorker"in navigator)', 'if(location.protocol==="https:"&&"serviceWorker"in navigator)')
for suffix in ("audio.worklet.js", "audio.position.worklet.js"):
    lookup = f"`${{loadPath}}.{suffix}`"
    if lookup not in engine:
        raise ValueError("Missing Godot worklet lookup for " + suffix)
    engine = engine.replace(lookup, json.dumps(data_url(runtime / ("index." + suffix), "text/javascript")))

reader = """
async function embeddedResource(file) {
    const chunks = Array.from(document.querySelectorAll('[data-game="' + file + '"]'));
    if (!chunks.length) throw new Error("Missing embedded file " + file);
    let next = 0;
    const compressed = new ReadableStream({
        pull(controller) {
            const part = chunks[next];
            let bytes;
            if (Uint8Array.fromBase64) {
                bytes = Uint8Array.fromBase64(part.textContent);
            } else {
                const binary = atob(part.textContent);
                bytes = new Uint8Array(binary.length);
                for (let i = 0; i < bytes.length; i++) bytes[i] = binary.charCodeAt(i);
            }
            controller.enqueue(bytes);
            part.remove();
            chunks[next++] = null;
            if (next === chunks.length) controller.close();
        }
    });
    return new Response(compressed.pipeThrough(new DecompressionStream("gzip")), {
        headers: {"Content-Type": file.endsWith(".wasm") ? "application/wasm" : "application/octet-stream"}
    });
}
"""
settings = {"args": [], "executable": "index", "canvasResizePolicy": 2, "persistentPaths": [],
            "fileSizes": {"index.pck": pack.stat().st_size, "index.wasm": wasm.stat().st_size}}
launch = json.dumps(settings) + """;
const phone = /iPhone|iPod|Android.*Mobile/i.test(navigator.userAgent) || navigator.userAgentData?.mobile === true;
if (location.hash === "#test" || (phone && location.hash !== "#game")) {
    GODOT_CONFIG.args.push("--", "--try-controls");
} else {
    GODOT_CONFIG.persistentPaths = ["/userfs"];
}
"""
icon = data_url(runtime / "index.png", "image/png")
html = (project / "export_templates/game_web.html").read_text("utf-8")
for key, value in {
    "$GODOT_PROJECT_NAME": "Unyielding Twilight", "$GODOT_SPLASH_COLOR": "#201b18",
    "$GODOT_SPLASH_CLASSES": "show-image--true fullsize--false use-filter--true",
    "$GODOT_SPLASH": icon, "$GODOT_HEAD_INCLUDE": '<link rel="icon" href="' + icon + '">',
    "$GODOT_CONFIG": launch, "$GODOT_THREADS_ENABLED": "false"
}.items():
    html = html.replace(key, value)
before, after = html.split('<script src="$GODOT_URL"></script>')
args.output.parent.mkdir(parents=True, exist_ok=True)
with args.output.open("w", encoding="utf-8", newline="\n") as output:
    output.write(before)
    for name, source in (("index.wasm", wasm), ("index.pck", pack)):
        compressed = gzip.compress(source.read_bytes(), compresslevel=6, mtime=0)
        chunk_size = 192 * 1024
        for offset in range(0, len(compressed), chunk_size):
            chunk = compressed[offset:offset + chunk_size]
            output.write(f'<script type="application/octet-stream" data-game="{name}">')
            output.write(base64.b64encode(chunk).decode("ascii"))
            output.write("</script>\n")
    output.write("<script>\n" + reader + engine.replace("</script", "<\\/script") + "\n</script>")
    output.write(after)
print(args.output, args.output.stat().st_size)
