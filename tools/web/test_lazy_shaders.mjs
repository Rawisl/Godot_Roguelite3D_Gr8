// Checks lazy_shaders.js against a stand-in for WebGL that notes every call:  node tools/web/test_lazy_shaders.mjs
import {readFileSync} from 'node:fs';

const calls = [];
let refuse = false;
class WebGL2RenderingContext {
	isContextLost() { return false; }
}
const returns = {
	createShader: () => ({}), createProgram: () => ({}), getProgramParameter: () => !refuse, getShaderParameter: () => true,
	getProgramInfoLog: () => 'log', getShaderInfoLog: () => '', getShaderSource: () => '',
	getUniformLocation: (p, n) => (n === 'absent' ? null : {n}), getUniformBlockIndex: (p, n) => (n === 'NoBlock' ? 4294967295 : 7),
};
for (const name of ['createShader', 'shaderSource', 'compileShader', 'getShaderParameter', 'getShaderInfoLog', 'getShaderSource', 'attachShader',
	'detachShader', 'deleteShader', 'createProgram', 'linkProgram', 'deleteProgram', 'getProgramParameter', 'getProgramInfoLog', 'getUniformLocation',
	'getUniformBlockIndex', 'uniformBlockBinding', 'useProgram', 'getParameter', 'uniform1i', 'uniform4fv', 'uniformMatrix4fv', 'drawArrays', 'drawElements',
	'drawArraysInstanced', 'drawElementsInstanced', 'drawRangeElements', 'beginTransformFeedback', 'endTransformFeedback', 'validateProgram',
	'viewport', 'colorMask', 'depthMask', 'enable', 'disable']) {
	WebGL2RenderingContext.prototype[name] = function (...args) {
		calls.push([name, ...args]);
		return returns[name] ? returns[name](...args) : undefined;
	};
}
globalThis.WebGL2RenderingContext = WebGL2RenderingContext;
globalThis.location = {search: ''};
// With a number of its own for the fight, to tell it from the one behind a loading screen.
const IN_USE = 5;
const file = readFileSync(new URL('./lazy_shaders.js', import.meta.url), 'utf8');
const source = file.replace(/const MOST_IN_USE = \d+;/, `const MOST_IN_USE = ${IN_USE};`);
(0, eval)(source);

let failed = 0;
const check = (ok, what) => { console.log((ok ? 'PASS ' : 'FAIL ') + what); failed += ok ? 0 : 1; };
const count = (name) => calls.filter((c) => c[0] === name).length;
const gl = new WebGL2RenderingContext();
gr8LazyShaders(gl);

const make = () => {
	const program = gl.createProgram();
	const shaders = ['vertex', 'fragment'].map((source) => {
		const shader = gl.createShader(1);
		gl.shaderSource(shader, source);
		gl.compileShader(shader);
		check(gl.getShaderParameter(shader, 35713) === true, 'a waiting shader is said to have compiled');
		gl.attachShader(program, shader);
		return shader;
	});
	gl.linkProgram(program);
	return [program, shaders];
};
const [program, shaders] = make();
check(gl.getProgramParameter(program, 35714) === true && count('compileShader') + count('linkProgram') === 0, 'a new program only waits');
gl.useProgram(program);
const values = new Float32Array([0, 1, 2, 3, 4, 5]);
const there = gl.getUniformLocation(program, 'there');
gl.uniform4fv(there, values, 1, 4);
gl.uniform1i(gl.getUniformLocation(program, 'absent'), 3);
gl.uniform1i(gl.getUniformLocation(program, 'unit'), 1);
gl.uniform1i(gl.getUniformLocation(program, 'unit'), 2);
values.fill(9);
gl.uniformBlockBinding(program, gl.getUniformBlockIndex(program, 'Block'), 5);
gl.uniformBlockBinding(program, gl.getUniformBlockIndex(program, 'NoBlock'), 6);
gl.deleteShader(shaders[0]);
gl.useProgram(null);
check(count('compileShader') + count('uniform1i') + count('uniformBlockBinding') + count('deleteShader') === 0, 'and so does all that is set on it');

const other = make()[0];
gl.useProgram(other);
gl.useProgram(program);
calls.length = 0;
gl.drawArrays(4, 0, 3);
const order = calls.map((c) => c[0]);
check(count('compileShader') === 2 && count('linkProgram') === 1 && order.at(-1) === 'drawArrays', 'the first draw compiles it, then draws');
check(order.indexOf('deleteShader') > order.indexOf('linkProgram'), 'a shader deleted meanwhile goes after the link');
const letGo = shaders.map((shader) => calls.filter((c) => c.includes(shader)).map((c) => c[0] + (c[2] === '' ? ' empty' : '')).slice(-3).join());
check(letGo.every((last) => last === 'detachShader,shaderSource empty,deleteShader') && order.indexOf('detachShader') > order.lastIndexOf('getProgramParameter'),
	'once it is linked it lets go of both its shaders and their text');
const four = calls.find((c) => c[0] === 'uniform4fv');
check([...four[2]].join() === '1,2,3,4', 'a value is the one set then, not what the memory holds now');
check(calls.filter((c) => c[0] === 'uniform1i').map((c) => c[2]).join() === '3,2', 'the last value of a uniform counts');
check(calls.filter((c) => c[0] === 'uniformBlockBinding').map((c) => c[2] + ':' + c[3]).join() === '7:5', 'blocks are bound by their real index, absent ones not at all');
calls.length = 0;
gl.uniform4fv(there, values, 1, 4);
gl.drawArrays(4, 0, 3);
check(calls.length === 2 && calls[0][1].n === 'there' && calls[0][2] === values, 'after that calls go straight through');
check(gr8Shaders.made === 2 && gr8Shaders.compiled === 1, 'the program nothing drew with never compiled');
gl.deleteProgram(other);

// The text of a shader, held in pieces until it compiles.
const text = (own) => `#define ${own}\n#ifdef A\nfloat a;\n#endif\n#ifdef B\nfloat b; // "\\ é\n#endif // B\nvoid main() {}\n`;
const before = gr8Shaders.pieces;
const [first, second] = ['ONE', 'TWO'].map((own) => {
	const made = gl.createProgram();
	const shader = gl.createShader(1);
	gl.shaderSource(shader, text(own));
	gl.compileShader(shader);
	gl.attachShader(made, shader);
	gl.linkProgram(made);
	return [made, shader];
});
check(gr8Shaders.pieces - before === 4, 'what two shaders have in common is held once');
check(gl.getShaderSource(second[1]) === text('TWO'), 'a waiting shader still tells its text');
gl.detachShader(...first);
gl.useProgram(first[0]);
calls.length = 0;
gl.drawArrays(4, 0, 3);
check(calls.find((c) => c[0] === 'shaderSource')[2] === text('ONE'), 'it compiles from the very text it was given');
check(count('detachShader') === 1 && calls.findIndex((c) => c[0] === 'detachShader') > calls.findIndex((c) => c[0] === 'linkProgram'),
	'a shader detached before the first draw is still linked with');
calls.length = 0;
gl.detachShader(...first);
check(count('detachShader') === 0, 'and not detached twice');

refuse = true;
const said = [];
console.error = (text) => said.push(text);
gl.useProgram(make()[0]);
gl.beginTransformFeedback(0);
check(said.length === 1 && gr8Shaders.failed === 1, 'a program the browser refuses is reported');

// Behind a loading screen, on a browser that compiles at once.
refuse = false;
const ready = new Set();
const frames = [];
globalThis.requestAnimationFrame = (then) => frames.push(then);
returns.getProgramParameter = (program, name) => (name === 0x91B1 ? ready.has(program) : true);
WebGL2RenderingContext.prototype.getExtension = (name) => (name === 'KHR_parallel_shader_compile' ? {} : null);
const many = new WebGL2RenderingContext();
gr8LazyShaders(many);
const makeOf = (source) => {
	const made = many.createProgram();
	const shader = many.createShader(1);
	many.shaderSource(shader, source);
	many.compileShader(shader);
	many.attachShader(made, shader);
	many.linkProgram(made);
	return made;
};
// As in Godot, every 3D shader asks whether it draws a shadow, and only the ones that do have it defined.
const SCENE = '#if defined(RENDER_SHADOWS)\n#endif\nuniform highp mat4 world_transform;', STEP = 'mat4 emission_transform;';
const SHADOW = '#define RENDER_SHADOWS\n' + SCENE;
// The canvas as the engine names it, in its own form and with code of the game's own.
const CANVAS = 'layout(std140) uniform CanvasData { //ubo:0', OWN_CANVAS = '#define FRAGMENT_CODE_USED\n' + CANVAS;
const drawWith = (made) => { many.useProgram(made); calls.length = 0; many.drawArrays(4, 0, 3); return count('drawArrays'); };
calls.length = 0;
const scissor = [many.getParameter(3089)];
many.enable(3089);
scissor.push(many.getParameter(3089));
many.disable(3089);
scissor.push(many.getParameter(3089));
check(scissor.join() === 'false,true,false' && count('getParameter') === 0 && count('enable') === 1, 'the browser is not asked whether the scissor is on');
many.getParameter(3379);
check(count('getParameter') === 1, 'it is asked for the rest');
check(globalThis.godotShadersPending === 0 && globalThis.godotShadersHiddenViews === true, 'the game is told that programs compile at once');
globalThis.godotShadersBackground = true;
const scene = makeOf(SCENE);
check(drawWith(scene) === 0 && count('linkProgram') === 0 && frames.length === 1, 'covered, a draw whose program is not ready is left out');
check(globalThis.godotShadersPending === 1 && count('linkProgram') === 1 && drawWith(scene) === 0, 'its program compiles meanwhile and is counted');
ready.add(scene);
check(globalThis.godotShadersPending === 0 && drawWith(scene) === 1 && count('linkProgram') === 0, 'once ready it draws without compiling again');
check(drawWith(makeOf('the sky, drawn once')) === 1, 'what may be drawn a single time is never left out');
check(drawWith(makeOf(CANVAS)) === 1, 'nor is the logo or the text of the loading screen');
const panel = makeOf(OWN_CANVAS);
check(drawWith(panel) === 0 && globalThis.godotShadersPending === 1, 'a canvas shader of the game waits like a 3D one');
ready.add(panel);
check(globalThis.godotShadersPending === 0 && drawWith(panel) === 1, 'and is drawn once it is ready');
const particles = makeOf(STEP);
const step = () => {
	many.useProgram(particles);
	calls.length = 0;
	many.beginTransformFeedback(0);
	many.drawArrays(0, 0, 3);
	many.endTransformFeedback();
	return calls.length;
};
check(step() === 0, 'a particle step is left out whole');
check(globalThis.godotShadersPending === 1 && step() === 0, 'and still is while its program compiles');
ready.add(particles);
check(globalThis.godotShadersPending === 0 && step() > 0 && count('linkProgram') === 0, 'once ready the particles move');
many.useProgram(makeOf('skeleton_texture'));
calls.length = 0;
many.beginTransformFeedback(0);
many.drawArrays(0, 0, 3);
many.endTransformFeedback();
check(count('beginTransformFeedback') + count('drawArrays') + count('endTransformFeedback') === 3, 'a skinning step never is');
const crowd = Array.from({length: 40}, () => makeOf(SCENE));
crowd.forEach(drawWith);
calls.length = 0;
const pending = globalThis.godotShadersPending;
check(pending >= 40 && count('linkProgram') === 12, 'no more than 12 programs compile at once');
const linked = () => calls.filter((c) => c[0] === 'linkProgram').map((c) => c[1]);
check(linked().every((made, i) => made === crowd[i]), 'and they start in the order they were drawn');
crowd.forEach((made) => many.deleteProgram(made));
check(globalThis.godotShadersPending <= 1, 'a deleted program is waited for no more');
globalThis.godotShadersBackground = 2;
many.viewport(0, 0, 1600, 900);
check(drawWith(makeOf(SCENE)) === 1, 'in the menu, what the player sees compiles as it is drawn');
many.viewport(0, 0, 46, 44);
check(drawWith(makeOf(SCENE)) === 0, 'and what the hidden view draws is left out, at a lower 3D resolution too');
many.viewport(0, 0, 1600, 900);
many.colorMask(false, false, false, false);
check(drawWith(makeOf(SHADOW)) === 0, 'so is a shadow');
check(drawWith(makeOf(SCENE)) === 1, 'but not the depth of a solid thing, drawn ahead of its colour');
many.colorMask(true, true, true, true);
many.useProgram(makeOf(STEP));
calls.length = 0;
many.beginTransformFeedback(0);
check(count('beginTransformFeedback') === 1, 'particles in the menu are never left out');
globalThis.godotShadersBackground = true;
const label = makeOf(OWN_CANVAS);
drawWith(label);
globalThis.godotShadersPending;
globalThis.godotShadersBackground = 3;
check(globalThis.godotShadersEffects === true && drawWith(makeOf(SCENE)) === 1, 'in a fight a solid thing is always drawn');
many.enable(3042);
check(drawWith(makeOf(SCENE)) === 1, 'and so is one that blends but hides what is behind it');
many.depthMask(false);
const effect = makeOf(SCENE);
check(drawWith(effect) === 0, 'an effect whose program is not ready is left out');
globalThis.godotShadersPending;
ready.add(effect);
globalThis.godotShadersPending;
check(drawWith(effect) === 1 && count('linkProgram') === 0, 'and drawn once it is');
check(drawWith(makeOf(OWN_CANVAS)) === 1, 'the interface is always drawn');
check(drawWith(label) === 1, 'also when its program began to compile behind the loading screen');
many.useProgram(makeOf(STEP));
calls.length = 0;
many.beginTransformFeedback(0);
check(count('beginTransformFeedback') === 1, 'particles in a fight are never left out');
many.disable(3042);
many.depthMask(true);
many.colorMask(false, false, false, false);
check(drawWith(makeOf(SHADOW)) === 0, 'a shadow is left out');
check(drawWith(makeOf(SCENE)) === 1, 'the depth of a solid thing, drawn ahead of its colour, is not');
many.colorMask(true, true, true, true);
many.viewport(0, 0, 61, 59);
check(drawWith(makeOf(SCENE)) === 0, 'and so is what a hidden view draws during the fight');
// What the checks above left waiting is finished first.
const answer = returns.getProgramParameter;
returns.getProgramParameter = () => true;
while (globalThis.godotShadersPending) { /* each look takes over what is ready */ }
returns.getProgramParameter = answer;
const ahead = Array.from({length: 40}, () => makeOf(SCENE));
ahead.forEach(drawWith);
globalThis.godotShadersPending;
many.viewport(0, 0, 1600, 900);
many.enable(3042);
many.depthMask(false);
const seen = makeOf(SCENE);
drawWith(seen);
drawWith(ahead[39]);
const during = ahead.filter((made) => made.gr8.started);
check(during.length === IN_USE, 'fewer compile at once during the fight');
during.forEach((made) => ready.add(made));
calls.length = 0;
globalThis.godotShadersPending;
check(linked()[0] === seen && linked()[1] === ahead[39], 'what the player waits for goes before what a hidden view warms up');
many.viewport(0, 0, 1600, 900);
globalThis.godotShadersBackground = false;
check(drawWith(makeOf(SCENE)) === 1, 'when nothing asks for it every draw is made');

globalThis.location.search = '?lazy_shaders=0';
const plain = new WebGL2RenderingContext();
gr8LazyShaders(plain);
check(!Object.hasOwn(plain, 'linkProgram'), '?lazy_shaders=0 leaves the context alone');
process.exit(failed ? 1 : 0);
