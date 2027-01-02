"""Patches an exported Godot web build where the engine's browser code costs a phone too much memory.

1. Sounds share their decoded buffer. Godot's web audio (GodotAudio.Sample.getAudioBuffer) hands
   every playback, and every turn of a looping sound, a fresh full copy of the decoded sound.
   Nothing writes to that copy: it only becomes the buffer of an AudioBufferSourceNode, and Web
   Audio lets any number of those share one AudioBuffer. On an iPhone the copies came to about
   660 MB over a 19-minute run.

2. The uniform table of a shader program leaves out uniform-block members. Emscripten's WebGL code
   (webglPrepareUniformLocationsBeforeFirstUse) lists every active uniform of a program in plain
   JavaScript objects, the members of Godot's uniform blocks (SceneDataBlock.data.*, the light
   blocks) included, though a block member has no uniform location and is never looked up. With
   about 800 programs in a run that was over 430 000 entries and 640 000 more for their locations.

3. A sound's channel nodes are reused. For every sound it plays, Godot's web audio builds a channel
   splitter, six gains and a channel merger (GodotAudio.SampleNodeBus) and throws them away when the
   sound ends: about 46 000 audio nodes over a 21-minute run on an iPhone, where Safari collects them
   so slowly that up to 6 000 were still alive. A finished set now waits in a pool, still wired
   inside, and the next sound takes it: only the merger is connected to the bus again, and the next
   sound sets the gains as it starts.

4. WebGL object names are reused. Emscripten names every buffer, texture, vertex array and so on
   from one counter that only goes up, and each time it names an object it pads that kind's table
   with empty slots up to the counter. Godot makes and deletes buffers and vertex arrays by the
   hundred thousand (warm-up, dynamic meshes), so within minutes the counter was past 1.2 million
   and eight tables held 1.2 million slots each. On Edge the live JS heap grew from 9 to 196 MB over
   30 waves; on an iPhone Safari closed the tab after about 20 minutes. With this patch the heap
   stayed at 8-11 MB over the same 30 waves. A
   deleted name now goes on its table's free list and the next object of that kind takes it, as a
   native OpenGL driver does, so the counter only grows with the most objects alive at once.

5. Shader programs compile when they are first drawn with (lazy_shaders.js, which says why). More than
   half of what Godot makes is never drawn with, and behind a loading screen the browser compiles many
   at once. The project's patched template (tools/web/engine/) compiles in the background itself; its
   build gets the file too, with that switched off (window.godotShadersSync), so one of the two does the
   waiting and the template keeps its other changes. A patched build without the switch gets neither, and
   so does any build with --no-lazy-shaders, where the patched engine keeps its own background compile. --shaders-at-once=<number> sets how many the browser compiles
   at the same time behind a loading screen, --shaders-in-use=<number> how many while the player is in the
   menu or a fight (MOST_AT_ONCE and MOST_IN_USE in lazy_shaders.js), also in a build patched before.

6. The pack is held once while it loads. The engine's page code collects the download in pieces, joins them
   into one buffer, and its file system copies that again: two to three times the pack at once, at the moment
   a phone is closest to its limit. The download now goes straight into a buffer of the size the page names,
   and the file system keeps that buffer. The packs of the maps (gr8Packs in export_templates/game_web.html)
   skip the last copy too.

7. With --max-pixel-ratio=<number> the canvas has at most that many pixels to a point of the page, and the
   browser stretches it over the screen. A phone with three of them draws the interface at 2.25 times the pixels
   of one with two, in every frame, which costs heat and shows little. The game reads the number back
   (globalThis.gr8MaxPixelRatio) and keeps the 3D as sharp as before (QualitySettings.apply_render_scale).

8. The end of a text is looked for by the browser. The engine's page code went through it byte by byte in JavaScript,
   and every shader Godot makes is a text of some hundred thousand.

9. The engine's memory is asked for at the start, all that two rounds of the four maps take, instead of a fifth more
   each time it runs out.

10. The decoded sounds can be let go of. The engine keeps each for as long as its stream is loaded, which for the game's
   library is always. gr8KeepSounds drops all but the ones it is given and those still playing (SoundWarmup._let_go).

    python tools/web/patch_web_build.py [--max-pixel-ratio=<number>] [--no-lazy-shaders] [--shaders-at-once=<number>] [--shaders-in-use=<number>] <build folder>...

Fails when a pattern is missing, so an engine update that changes the code is noticed.
"""
import pathlib
import re
import sys

# Reads a download into one buffer of the size the page gives. That size is exact for the packs; should it ever be
# wrong, the buffer grows or is cut, and the file still comes out whole.
READ_INTO = """function gr8ReadInto(response, status, size) {
		let bytes = new Uint8Array(size);
		let at = 0;
		const reader = response.body.getReader();
		const next = () => reader.read().then(({ done, value }) => {
			if (done) {
				status.done = true;
				return at === bytes.length ? bytes.buffer : bytes.slice(0, at).buffer;
			}
			if (at + value.length > bytes.length) {
				const longer = new Uint8Array(Math.max(at + value.length, Math.ceil(bytes.length * 1.25)));
				longer.set(bytes.subarray(0, at));
				bytes = longer;
			}
			bytes.set(value, at);
			at += value.length;
			status.loaded = at;
			return next();
		});
		return next();
	}

	"""

PATCHES = [
    ("a download goes into one buffer",
     "function loadFetch(file, tracker, fileSize, raw) {",
     READ_INTO + "function loadFetch(file, tracker, fileSize, raw) {"),
    ("the pack is read that way",
     "const tr = getTrackedResponse(response, tracker[file]);",
     "if (!raw && fileSize > 0 && response.body) {\n\t\t\t\treturn gr8ReadInto(response, tracker[file], fileSize);\n\t\t\t}\n"
     "\t\t\tconst tr = getTrackedResponse(response, tracker[file]);"),
    # Whoever hands a buffer over (the preloader, gr8Packs, dropped files) lets go of it right after.
    ("the file system keeps the buffer it is given",
     "FS.writeFile(path,new Uint8Array(buffer))",
     "FS.writeFile(path,new Uint8Array(buffer),{canOwn:true})"),
    # gr8Packs of the page puts packs away there.
    ("the page can reach the file system",
     "copy_to_fs:function(path,buffer){",
     "copy_to_fs:function(path,buffer){globalThis.gr8FS=FS;"),
    # 336 MB at the first need: memory not used yet takes no room, while each later growth may copy all of it, with both
    # copies held, and the last one fell into the loading of the fourth map. Past that it grows by 32 MB, not by a fifth.
    ("the engine's memory grows once at the start",
     "var overGrownHeapSize=oldSize*(1+.2/cutDown);overGrownHeapSize=Math.min(overGrownHeapSize,requestedSize+100663296);",
     "var overGrownHeapSize=cutDown===1&&oldSize<352321536?352321536:oldSize+33554432/cutDown;"),
    ("the browser looks for the end of a text",
     "if(ignoreNul)return maxIdx;while(",
     "if(ignoreNul)return maxIdx;if(maxBytesToRead===undefined&&heapOrArray.buffer){var gr8End=heapOrArray.indexOf(0,idx);"
     "return gr8End<0?Math.max(idx,heapOrArray.length):gr8End}while("),
    ("sounds share their decoded buffer",
     "getAudioBuffer(){return this._duplicateAudioBuffer()}",
     "getAudioBuffer(){return this._audioBuffer}"),
    ("the page can let go of decoded sounds",
     "function _godot_audio_sample_register_stream(streamObjectIdStrPtr,framesPtr,framesTotal,loopModeStrPtr,loopBegin,loopEnd){",
     "function _godot_audio_sample_register_stream(streamObjectIdStrPtr,framesPtr,framesTotal,loopModeStrPtr,loopBegin,loopEnd){"
     "globalThis.gr8KeepSounds=globalThis.gr8KeepSounds||(ids=>{const kept=new Set(ids);"
     "for(const node of GodotAudio.sampleNodes.values())kept.add(String(node.streamObjectId));"
     "for(const id of [...GodotAudio.samples.keys()])if(!kept.has(String(id)))GodotAudio.samples.delete(id)});"),
    ("uniform tables skip uniform-block members",
     "var numActiveUniforms=GLctx.getProgramParameter(program,35718);for(i=0;i<numActiveUniforms;++i){var u=GLctx.getActiveUniform(program,i);",
     "var numActiveUniforms=GLctx.getProgramParameter(program,35718);var gr8Indices=[];for(i=0;i<numActiveUniforms;++i)gr8Indices.push(i);"
     "var gr8Blocks=numActiveUniforms&&GLctx.getActiveUniforms?GLctx.getActiveUniforms(program,gr8Indices,35386):null;"
     "for(i=0;i<numActiveUniforms;++i){if(gr8Blocks&&gr8Blocks[i]!==-1)continue;var u=GLctx.getActiveUniform(program,i);"),
    ("a sound's channel nodes come from a pool",
     "static create(bus){return new GodotAudio.SampleNodeBus(bus)}",
     "static create(bus){const pool=GodotAudio.gr8BusPool||(GodotAudio.gr8BusPool=[]);const reused=pool.pop();"
     "if(reused){reused._bus=bus;reused._channelMerger.connect(bus.getInputNode());return reused}"
     "return new GodotAudio.SampleNodeBus(bus)}"),
    ("a finished sound's channel nodes go back to the pool",
     "clear(){this._bus=null;this._channelSplitter.disconnect();this._channelSplitter=null;this._l.disconnect();this._l=null;"
     "this._r.disconnect();this._r=null;this._sl.disconnect();this._sl=null;this._sr.disconnect();this._sr=null;"
     "this._c.disconnect();this._c=null;this._lfe.disconnect();this._lfe=null;this._channelMerger.disconnect();this._channelMerger=null}",
     "clear(){this._bus=null;this._channelMerger.disconnect();const pool=GodotAudio.gr8BusPool||(GodotAudio.gr8BusPool=[]);"
     "if(pool.length<256){pool.push(this);return}this._channelSplitter.disconnect();this._channelSplitter=null;"
     "this._l.disconnect();this._r.disconnect();this._sl.disconnect();this._sr.disconnect();this._c.disconnect();"
     "this._lfe.disconnect();this._channelMerger=null}"),
    ("WebGL names come from a free list first",
     "getNewId:table=>{var ret=GL.counter++;",
     "getNewId:table=>{var gr8Free=table.gr8Free;if(gr8Free&&gr8Free.length)return gr8Free.pop();var ret=GL.counter++;"),
    ("a deleted WebGL buffer name goes on the free list",
     "GL.buffers[id]=null",
     "GL.buffers[id]&&(GL.buffers.gr8Free||(GL.buffers.gr8Free=[])).push(id),GL.buffers[id]=null"),
    ("a deleted WebGL framebuffer name goes on the free list",
     "GL.framebuffers[id]=null",
     "GL.framebuffers[id]&&(GL.framebuffers.gr8Free||(GL.framebuffers.gr8Free=[])).push(id),GL.framebuffers[id]=null"),
    ("a deleted WebGL program name goes on the free list",
     "GL.programs[id]=null",
     "GL.programs[id]&&(GL.programs.gr8Free||(GL.programs.gr8Free=[])).push(id),GL.programs[id]=null"),
    ("a deleted WebGL query name goes on the free list",
     "GL.queries[id]=null",
     "GL.queries[id]&&(GL.queries.gr8Free||(GL.queries.gr8Free=[])).push(id),GL.queries[id]=null"),
    ("a deleted WebGL renderbuffer name goes on the free list",
     "GL.renderbuffers[id]=null",
     "GL.renderbuffers[id]&&(GL.renderbuffers.gr8Free||(GL.renderbuffers.gr8Free=[])).push(id),GL.renderbuffers[id]=null"),
    ("a deleted WebGL shader name goes on the free list",
     "GL.shaders[id]=null",
     "GL.shaders[id]&&(GL.shaders.gr8Free||(GL.shaders.gr8Free=[])).push(id),GL.shaders[id]=null"),
    ("a deleted WebGL sync name goes on the free list",
     "GL.syncs[id]=null",
     "GL.syncs[id]&&(GL.syncs.gr8Free||(GL.syncs.gr8Free=[])).push(id),GL.syncs[id]=null"),
    ("a deleted WebGL texture name goes on the free list",
     "GL.textures[id]=null",
     "GL.textures[id]&&(GL.textures.gr8Free||(GL.textures.gr8Free=[])).push(id),GL.textures[id]=null"),
    ("a deleted WebGL vertex array name goes on the free list",
     "GL.vaos[id]=null",
     "GL.vaos[id]&&(GL.vaos.gr8Free||(GL.vaos.gr8Free=[])).push(id),GL.vaos[id]=null"),]

# Applied together with lazy_shaders.js at the top of index.js.
LAZY_MARK = "globalThis.gr8LazyShaders = function"
# Option -> the number of lazy_shaders.js it sets.
NUMBERS = {"--shaders-at-once": "MOST_AT_ONCE", "--shaders-in-use": "MOST_IN_USE"}
MOST_SHADERS = 64
# The patched template's own switch for its background compile, set before the engine starts.
SYNC_SWITCH = "godotShadersSync"
SYNC_OFF = f"globalThis.{SYNC_SWITCH} = true;\n"
LAZY_PATCHES = [
    ("programs compile when first drawn with",
     "registerContext:(ctx,webGLContextAttributes)=>{",
     "registerContext:(ctx,webGLContextAttributes)=>{globalThis.gr8LazyShaders(ctx);"),
    # Emscripten numbers the uniforms a program really has, which needs the program compiled. A waiting
    # one numbers the names it is asked for; one it does not have is set without effect.
    ("uniforms of a waiting program go by name",
     "_emscripten_glGetUniformLocation=(program,name)=>{name=UTF8ToString(name);if(program=GL.programs[program]){",
     "_emscripten_glGetUniformLocation=(program,name)=>{name=UTF8ToString(name);if(program=GL.programs[program]){"
     "if(program.gr8){if(!program.gr8Ids){program.gr8Ids=new Map;program.uniformLocsById={}}"
     "if(!program.gr8Ids.has(name)){program.uniformLocsById[program.gr8Ids.size]=GLctx.getUniformLocation(program,name);"
     "program.gr8Ids.set(name,program.gr8Ids.size)}return program.gr8Ids.get(name)}"),
]
# The limit on the canvas's pixels.
RATIO_OPTION = "--max-pixel-ratio"
RATIO_LINE = re.compile(r"^globalThis\.gr8MaxPixelRatio = [0-9.]+;\n", re.M)
RATIO_PATCH = ("the canvas keeps to a highest pixel ratio",
     "return GodotDisplayScreen.hidpi?window.devicePixelRatio||1:1}",
     "return GodotDisplayScreen.hidpi?Math.min(window.devicePixelRatio||1,globalThis.gr8MaxPixelRatio||1/0):1}")


def compiles_in_background(folder: pathlib.Path) -> bool:
    """A build of the project's patched template (see art/warmup/warmup_view.gd)."""
    texts = [path.read_bytes() for path in (folder / "index.wasm", folder / "index.js") if path.exists()]
    # lazy_shaders.js, once put in, holds the same name.
    return any(b"godotShadersPending" in text and LAZY_MARK.encode() not in text for text in texts)


def patch(folder: pathlib.Path, lazy_shaders: bool = True, numbers: dict[str, int] | None = None, max_ratio: float = 0.0) -> None:
    script = folder / "index.js"
    text = script.read_text(encoding="utf-8")
    patches = list(PATCHES)
    switch = SYNC_SWITCH in text
    if lazy_shaders and (switch or not compiles_in_background(folder)):
        patches += LAZY_PATCHES
        if LAZY_MARK not in text:
            text = (pathlib.Path(__file__).parent / "lazy_shaders.js").read_text(encoding="utf-8") + text
            if switch:
                text = SYNC_OFF + text
                print(f"{script}: the patched template's own background compile is off")
    else:
        print(f"{script}: programs compile as Godot makes them")
    if max_ratio:
        patches.append(RATIO_PATCH)
        text = f"globalThis.gr8MaxPixelRatio = {max_ratio:g};\n" + RATIO_LINE.sub("", text)
    for what, old, new in patches:
        if new in text:
            print(f"{script}: {what} (already)")
            continue
        if text.count(old) != 1:
            sys.exit(f"{script}: cannot apply '{what}'; check the engine version")
        text = text.replace(old, new)
        print(f"{script}: {what}")
    for name, number in (numbers or {}).items() if LAZY_MARK in text else ():
        text, found = re.subn(rf"const {name} = \d+;", f"const {name} = {number};", text)
        if found != 1:
            sys.exit(f"{script}: cannot set {name}; check lazy_shaders.js")
        print(f"{script}: {name} is {number}")
    script.write_text(text, encoding="utf-8", newline="\n")


def numbers_of(args: list[str]) -> dict[str, int]:
    """The numbers given for NUMBERS, by their name in lazy_shaders.js."""
    numbers = {}
    for arg in args:
        option, _, value = arg.partition("=")
        if option not in NUMBERS:
            continue
        if not re.fullmatch(r"[0-9]+", value) or not 1 <= int(value) <= MOST_SHADERS:
            sys.exit(f"{option} takes a number from 1 to {MOST_SHADERS}, not '{value}'")
        numbers[NUMBERS[option]] = int(value)
    return numbers


def max_ratio_of(args: list[str]) -> float:
    """The number given for RATIO_OPTION, 0 for no limit."""
    for arg in args:
        option, _, value = arg.partition("=")
        if option == RATIO_OPTION:
            if not re.fullmatch(r"[0-9]+(\.[0-9]+)?", value) or not 1 <= float(value) <= 4:
                sys.exit(f"{RATIO_OPTION} takes a number from 1 to 4, not '{value}'")
            return float(value)
    return 0.0


if __name__ == "__main__":
    folders = [arg for arg in sys.argv[1:] if not arg.startswith("--")]
    if not folders:
        sys.exit(__doc__)
    for arg in folders:
        patch(pathlib.Path(arg), "--no-lazy-shaders" not in sys.argv, numbers_of(sys.argv), max_ratio_of(sys.argv))
