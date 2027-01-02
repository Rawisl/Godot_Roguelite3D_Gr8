// Compiles a shader program when it is first drawn with, instead of when Godot makes it.
//
// Godot's Compatibility renderer compiles every variant of a shader (colour and depth, each plain and
// instanced) in a default form as soon as the shader is used, then compiles the form the scene really
// asks for. In a first run on the web 613 of 1,095 programs were never drawn with, and they took 91 of the
// 131 seconds the browser spent compiling (Edge, RTX 3050).
//
// So compiling and linking are only noted down. Godot is told they went well, gets stand-ins for the uniform
// locations and block indices it asks for, and what it sets on the program is kept. The first draw (or
// transform feedback) with the program does all of it for real. Programs nothing draws with cost nothing.
//
// Behind a loading screen (window.godotShadersBackground is true, see art/warmup/warmup_view.gd) the browser
// compiles many programs at once: the first draw only starts the compile, and what draws with the program is
// left out until it is ready. window.godotShadersPending counts those not ready yet. One at a time, the 600
// programs of a first run held the page for 32 seconds. With godotShadersBackground at 2 the player is using
// the game (the main menu) while a hidden view of 61x59 pixels warms up: only what draws in that view or in a
// shadow map is left out. Needs KHR_parallel_shader_compile; a browser without it has no
// godotShadersPending, and the game warms up as before.
//
// In a run godotShadersBackground is 3. What no loading screen drew still compiles while the fight goes on: a see-through
// effect or a shadow whose program is new is left out for the few frames that takes, instead of holding the page for a
// tenth of a second or more. Solid things are always drawn, waiting for their program: the ground takes another one
// when a lamp comes near, and must not blink. That goes for their depth too, which Godot draws ahead of their colour:
// the colour writes none, so without it the sky and the ground would be painted over them.
//
// Godot keeps every shader for as long as its program. The browser then holds the text of each in the page and what it made
// of it in the GPU process, over 400 MB once all three maps were opened. So a text is held in pieces all shaders share
// until it compiles, and a program lets go of its shaders once it is linked: it needs them no more.
//
// patch_web_build.py puts this file at the top of index.js and calls gr8LazyShaders on Godot's context.
// ?lazy_shaders=0 in the address turns it off, to compare or to rule it out when something looks wrong.
globalThis.gr8LazyShaders = function (gl) {
	if (gl.gr8Lazy || typeof WebGL2RenderingContext === 'undefined' || !(gl instanceof WebGL2RenderingContext)
			|| /[?&]lazy_shaders=0/.test(globalThis.location ? location.search : '')) {
		return;
	}
	const COMPILE_STATUS = 35713, LINK_STATUS = 35714, CURRENT_PROGRAM = 35725, BLEND = 3042, INVALID_INDEX = 4294967295;
	const COMPLETION_STATUS = 0x91B1;
	// Programs the browser compiles at once behind a loading screen, and while the player is in the menu or a fight; the
	// rest wait their turn, so a phone does not hold hundreds of them. patch_web_build.py can set other numbers.
	const MOST_AT_ONCE = 12;
	const MOST_IN_USE = 12;
	// Milliseconds of a frame spent taking over programs the browser has finished, one program at the least: a dozen at once
	// held the boot screen's fox for half a second.
	const TAKE_OVER_MS = 8;
	// Programs made, compiled for real, and refused by the browser, and pieces of text held; for the console and the
	// measurements.
	const stats = globalThis.gr8Shaders = {made: 0, compiled: 0, failed: 0, pieces: 0};
	gl.gr8Lazy = true;
	const real = {};
	const wrap = (name, make) => {
		real[name] = gl[name].bind(gl);
		gl[name] = make(real[name]);
	};
	// The program Godot has in use. The browser has another one, or none, while this one is still waiting.
	let current = null;
	const waits = (program) => program && program.gr8 && program.gr8.waiting;

	// Stands for a uniform of a program, by name, before and after the program is real.
	class Uniform {
		constructor(name) {
			this.name = name;
			this.location = undefined;
		}

		in(program) {
			if (this.location === undefined) {
				this.location = real.getUniformLocation(program, this.name);
			}
			return this.location;
		}
	}

	// Nearly all of a shader's text is Godot's own code, the same in every other one: it is held as pieces, each once for all
	// the shaders that have it.
	const pieces = new Map();
	const PIECE_END = '\n#endif';
	const cut = (source) => {
		const parts = [];
		for (let at = 0, end; at < source.length; at = end) {
			end = source.indexOf(PIECE_END, at);
			end = end < 0 ? source.length : end + PIECE_END.length;
			const part = source.slice(at, end);
			let held = pieces.get(part);
			if (held === undefined) {
				// A copy, since a slice keeps the whole text it was cut from.
				held = JSON.parse(JSON.stringify(part));
				pieces.set(held, held);
				stats.pieces++;
			}
			parts.push(held);
		}
		return parts;
	};
	const textOf = (shader) => (shader.gr8Source ? shader.gr8Source.join('') : '');

	// Godot's shaders are told apart by names in their source: what is drawn anew every frame (3D objects, the 2D
	// canvas) and the particle step. The rest, the sky's light among it, may be drawn a single time and never left out.
	// Nor is the canvas in Godot's own form: the logo and the text of a loading screen are drawn with it, and it has few
	// programs. One with code of the game's own waits like a 3D object: a warm-up draws dozens of them in a frame.
	// Every shader of a 3D object names RENDER_SHADOWS; the ones that draw a shadow map define it.
	// Worked out the first time it is asked, which is before the program starts to compile and its source is let go.
	const kindOf = (program) => {
		const state = program.gr8;
		if (!state.kind) {
			const texts = state.shaders.map(textOf);
			const has = (name) => texts.some((text) => text.includes(name));
			const isInterface = has('uniform CanvasData');
			const hasOwnCode = has('#define FRAGMENT_CODE_USED') || has('#define VERTEX_CODE_USED');
			state.kind = {isInterface, isRedrawn: (isInterface && hasOwnCode) || has('mat4 world_transform;'),
				movesParticles: has('emission_transform'), castsShadow: has('#define RENDER_SHADOWS')};
		}
		return state.kind;
	};

	const compile = (shader) => {
		if (shader.gr8Source === undefined || shader.gr8Source === null) {
			return;
		}
		real.shaderSource(shader, textOf(shader));
		real.compileShader(shader);
		shader.gr8Source = null;
	};

	const bindBlock = (program, name, binding) => {
		const index = real.getUniformBlockIndex(program, name);
		if (index !== INVALID_INDEX) {
			real.uniformBlockBinding(program, index, binding);
		}
	};

	// Programs asked for behind a loading screen or in a run: those the browser compiles now, and those waiting to start, in
	// the order they were asked for. What the player's own picture waits for goes before what a hidden view warms up.
	const started = new Set(), urgent = new Set(), queued = new Set();
	const start = (program) => {
		const state = program.gr8;
		urgent.delete(program);
		queued.delete(program);
		if (!state.started) {
			state.started = true;
			state.shaders.forEach(compile);
			real.linkProgram(program);
		}
	};

	// Makes the program real, waiting for the browser where it has to.
	const build = (program) => {
		const state = program.gr8;
		start(program);
		started.delete(program);
		state.waiting = false;
		stats.compiled++;
		if (!real.getProgramParameter(program, LINK_STATUS) && !gl.isContextLost()) {
			stats.failed++;
			console.error('gr8LazyShaders: ' + real.getProgramInfoLog(program)
					+ state.shaders.map((shader) => '\n' + (real.getShaderInfoLog(shader) || '')).join(''));
		}
		for (const [name, binding] of state.blocks) {
			bindBlock(program, name, binding);
		}
		real.useProgram(program);
		for (const [uniform, [name, args]] of state.values) {
			real[name](uniform.in(program), ...args);
		}
		state.blocks = state.values = null;
		// Emptied as well: the page may hold a deleted shader, and with it the text, for as long as Godot knows its name.
		for (const shader of state.shaders) {
			real.detachShader(program, shader);
			real.shaderSource(shader, '');
			real.deleteShader(shader);
		}
		state.shaders = program.gr8Attached = null;
		if (program !== current) {
			real.useProgram(waits(current) ? null : current);
		}
	};

	const forget = (program) => {
		started.delete(program);
		urgent.delete(program);
		queued.delete(program);
	};
	// Takes over what the browser has finished and starts what waits for a place.
	const advance = () => {
		if (gl.isContextLost()) {
			started.clear();
			urgent.clear();
			queued.clear();
		}
		const until = performance.now() + TAKE_OVER_MS;
		for (const program of [...started]) {
			if (real.getProgramParameter(program, COMPLETION_STATUS)) {
				build(program);
				if (performance.now() >= until) {
					break;
				}
			}
		}
		const most = globalThis.godotShadersBackground === true ? MOST_AT_ONCE : MOST_IN_USE;
		for (const waiting of [urgent, queued]) {
			for (const program of waiting) {
				if (started.size >= most) {
					break;
				}
				start(program);
				started.add(program);
			}
		}
		return started.size + urgent.size + queued.size;
	};
	// Once a frame while any are left, so a program is taken over as soon as it is ready.
	let pumping = false;
	const pump = () => {
		if (!pumping && globalThis.requestAnimationFrame) {
			pumping = true;
			requestAnimationFrame(() => {
				pumping = false;
				if (advance()) {
					pump();
				}
			});
		}
	};
	const background = !!(gl.getExtension && gl.getExtension('KHR_parallel_shader_compile'))
		&& !/[?&]parallel_shaders=0/.test(location.search);
	if (background) {
		Object.defineProperty(globalThis, 'godotShadersPending', {get: advance, configurable: true});
		globalThis.godotShadersHiddenViews = true;
		globalThis.godotShadersEffects = true;
	}
	// Whether the picture drawn into is the hidden view (WarmupView.HIDDEN_SIZE), and whether only depth is drawn.
	let hiddenView = false, depthOnly = false;
	// Whether what is drawn is mixed with the picture behind it, and whether it hides what is drawn after it.
	let blends = false, hides = true;
	// A particle step is being left out, up to its endTransformFeedback.
	let skipsStep = false;
	// True when what is drawn now has to be left out: its program is not ready, and nobody sees it missing.
	const leftOut = (program, unseen, isEffect = false) => {
		const asked = globalThis.godotShadersBackground;
		if (!background || !(asked === true || ((asked === 2 || asked === 3) && unseen)
				|| (asked === 3 && isEffect && !kindOf(program).isInterface))) {
			return false;
		}
		const state = program.gr8;
		if (!state.started && !urgent.has(program) && (!hiddenView || !queued.has(program))) {
			if (!kindOf(program).isRedrawn && !kindOf(program).movesParticles) {
				return false;
			}
			queued.delete(program);
			(hiddenView ? queued : urgent).add(program);
			pump();
		}
		return true;
	};

	wrap('shaderSource', () => (shader, source) => {
		shader.gr8Source = cut(source);
	});
	wrap('compileShader', () => () => {});
	wrap('getShaderParameter', (then) => (shader, name) => {
		if (name === COMPILE_STATUS && shader.gr8Source) {
			return true;
		}
		return then(shader, name);
	});
	wrap('getShaderInfoLog', (then) => (shader) => (shader.gr8Source ? '' : then(shader)));
	wrap('getShaderSource', (then) => (shader) => textOf(shader) || then(shader));
	wrap('attachShader', (then) => (program, shader) => {
		then(program, shader);
		(program.gr8Attached || (program.gr8Attached = [])).push(shader);
		shader.gr8Program = program;
	});
	wrap('detachShader', (then) => (program, shader) => {
		// build() does it once the program is linked.
		if (!program.gr8) {
			then(program, shader);
		}
	});
	wrap('deleteShader', (then) => (shader) => {
		// The browser refuses to compile a shader once it is marked as deleted.
		if (shader && shader.gr8Source && waits(shader.gr8Program)) {
			shader.gr8Deleted = true;
		} else {
			then(shader);
		}
	});
	wrap('linkProgram', () => (program) => {
		stats.made++;
		program.gr8 = {waiting: true, shaders: program.gr8Attached || [], blocks: [], values: new Map(),
			uniforms: new Map(), blockNames: []};
	});
	wrap('deleteProgram', (then) => (program) => {
		if (waits(program)) {
			forget(program);
			for (const shader of program.gr8.shaders) {
				if (shader.gr8Deleted) {
					real.deleteShader(shader);
				}
				shader.gr8Source = null;
			}
			program.gr8 = null;
		}
		if (program === current) {
			current = null;
		}
		then(program);
	});
	wrap('getProgramParameter', (then) => (program, name) => {
		if (waits(program)) {
			if (name === LINK_STATUS) {
				return true;
			}
			build(program);
		}
		return then(program, name);
	});
	wrap('getProgramInfoLog', (then) => (program) => (waits(program) ? '' : then(program)));
	wrap('getUniformLocation', (then) => (program, name) => {
		if (!program.gr8) {
			return then(program, name);
		}
		let uniform = program.gr8.uniforms.get(name);
		if (!uniform) {
			uniform = new Uniform(name);
			program.gr8.uniforms.set(name, uniform);
		}
		return uniform;
	});
	// Blocks go by their place in blockNames, which means the same before and after the program is real.
	wrap('getUniformBlockIndex', (then) => (program, name) => {
		if (!program.gr8) {
			return then(program, name);
		}
		const names = program.gr8.blockNames;
		const known = names.indexOf(name);
		return known >= 0 ? known : names.push(name) - 1;
	});
	wrap('uniformBlockBinding', (then) => (program, index, binding) => {
		if (!program.gr8) {
			then(program, index, binding);
		} else if (program.gr8.waiting) {
			program.gr8.blocks.push([program.gr8.blockNames[index], binding]);
		} else {
			bindBlock(program, program.gr8.blockNames[index], binding);
		}
	});
	wrap('useProgram', (then) => (program) => {
		current = program || null;
		if (!waits(program)) {
			then(program);
		}
	});
	// Whether the scissor, blending, culling, depth and stencil tests are on; all are off in a new context. The engine asks
	// for the scissor at the end of every frame (blitOffscreenFramebuffer), and the browser only answers once the graphics
	// process has done all it was given: over half of the long frames while shaders compiled went into that wait.
	const switches = new Map([3089, BLEND, 2884, 2929, 2960].map((what) => [what, false]));
	wrap('getParameter', (then) => (name) => {
		if (name === CURRENT_PROGRAM) {
			return current;
		}
		return switches.has(name) ? switches.get(name) : then(name);
	});

	wrap('endTransformFeedback', (then) => () => {
		if (skipsStep) {
			skipsStep = false;
		} else {
			then();
		}
	});
	wrap('viewport', (then) => (x, y, width, height) => {
		// Its 3D is drawn smaller at a 3D resolution below 100%.
		hiddenView = width >= 30 && width <= 61 && Math.abs(height - width * 59 / 61) <= 1;
		then(x, y, width, height);
	});
	wrap('colorMask', (then) => (r, g, b, a) => {
		depthOnly = !(r || g || b || a);
		then(r, g, b, a);
	});
	wrap('depthMask', (then) => (on) => {
		hides = !!on;
		then(on);
	});
	for (const [name, on] of [['enable', true], ['disable', false]]) {
		wrap(name, (then) => (what) => {
			if (what === BLEND) {
				blends = on;
			}
			if (switches.has(what)) {
				switches.set(what, on);
			}
			then(what);
		});
	}

	// The values lie in the game's memory, which has moved on by the time the program is real.
	const keep = (args) => {
		const at = args.findIndex((arg) => ArrayBuffer.isView(arg));
		if (at < 0) {
			return args;
		}
		const from = args[at + 1] || 0;
		return [...args.slice(0, at), args[at].slice(from, args[at + 2] ? from + args[at + 2] : undefined)];
	};
	for (const name in WebGL2RenderingContext.prototype) {
		if (!/^uniform(\d|Matrix)/.test(name)) {
			continue;
		}
		wrap(name, (then) => (uniform, ...args) => {
			if (!(uniform instanceof Uniform)) {
				if (uniform) {
					then(uniform, ...args);
				}
			} else if (waits(current)) {
				current.gr8.values.set(uniform, [name, keep(args)]);
			} else {
				then(uniform.in(current), ...args);
			}
		});
	}
	for (const name of ['drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced', 'drawRangeElements',
			'beginTransformFeedback', 'validateProgram']) {
		wrap(name, (then) => (...args) => {
			if (skipsStep && name.startsWith('draw')) {
				return;
			}
			if (waits(current)) {
				if (name === 'beginTransformFeedback') {
					// Particles go on from where they were, behind a loading screen only: until their first step they are
					// drawn from an empty buffer. A skinned mesh is only posed when it moves, so its step is never left out.
					skipsStep = kindOf(current).movesParticles && leftOut(current, false);
				}
				if (skipsStep || (name.startsWith('draw') && leftOut(current, hiddenView || (depthOnly && kindOf(current).castsShadow), blends && !hides))) {
					return;
				}
				build(current);
			}
			then(...args);
		});
	}
};
