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
// patch_web_build.py puts this file at the top of index.js and calls gr8LazyShaders on Godot's context.
// ?lazy_shaders=0 in the address turns it off, to compare or to rule it out when something looks wrong.
globalThis.gr8LazyShaders = function (gl) {
	if (gl.gr8Lazy || typeof WebGL2RenderingContext === 'undefined' || !(gl instanceof WebGL2RenderingContext)
			|| /[?&]lazy_shaders=0/.test(globalThis.location ? location.search : '')) {
		return;
	}
	const COMPILE_STATUS = 35713, LINK_STATUS = 35714, CURRENT_PROGRAM = 35725, INVALID_INDEX = 4294967295;
	// Programs made, compiled for real, and refused by the browser; for the console and the measurements.
	const stats = globalThis.gr8Shaders = {made: 0, compiled: 0, failed: 0};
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

	const compile = (shader) => {
		if (shader.gr8Source === undefined || shader.gr8Source === null) {
			return;
		}
		real.shaderSource(shader, shader.gr8Source);
		real.compileShader(shader);
		shader.gr8Source = null;
	};

	const bindBlock = (program, name, binding) => {
		const index = real.getUniformBlockIndex(program, name);
		if (index !== INVALID_INDEX) {
			real.uniformBlockBinding(program, index, binding);
		}
	};

	const build = (program) => {
		const state = program.gr8;
		state.waiting = false;
		stats.compiled++;
		state.shaders.forEach(compile);
		real.linkProgram(program);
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
		for (const shader of state.detached) {
			real.detachShader(program, shader);
		}
		for (const shader of state.shaders) {
			if (shader.gr8Deleted) {
				real.deleteShader(shader);
			}
		}
		state.shaders = state.detached = null;
		if (program !== current) {
			real.useProgram(waits(current) ? null : current);
		}
	};

	wrap('shaderSource', () => (shader, source) => {
		shader.gr8Source = source;
	});
	wrap('compileShader', () => () => {});
	wrap('getShaderParameter', (then) => (shader, name) => {
		if (name === COMPILE_STATUS && shader.gr8Source) {
			return true;
		}
		return then(shader, name);
	});
	wrap('getShaderInfoLog', (then) => (shader) => (shader.gr8Source ? '' : then(shader)));
	wrap('getShaderSource', (then) => (shader) => shader.gr8Source || then(shader));
	wrap('attachShader', (then) => (program, shader) => {
		then(program, shader);
		(program.gr8Attached || (program.gr8Attached = [])).push(shader);
		shader.gr8Program = program;
	});
	wrap('detachShader', (then) => (program, shader) => {
		if (waits(program)) {
			program.gr8.detached.push(shader);
		} else {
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
		program.gr8 = {waiting: true, shaders: program.gr8Attached || [], detached: [], blocks: [], values: new Map(),
			uniforms: new Map(), blockNames: []};
	});
	wrap('deleteProgram', (then) => (program) => {
		if (waits(program)) {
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
	wrap('getParameter', (then) => (name) => (name === CURRENT_PROGRAM ? current : then(name)));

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
			if (waits(current)) {
				build(current);
			}
			then(...args);
		});
	}
};
