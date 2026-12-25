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
	'drawArraysInstanced', 'drawElementsInstanced', 'drawRangeElements', 'beginTransformFeedback', 'validateProgram']) {
	WebGL2RenderingContext.prototype[name] = function (...args) {
		calls.push([name, ...args]);
		return returns[name] ? returns[name](...args) : undefined;
	};
}
globalThis.WebGL2RenderingContext = WebGL2RenderingContext;
globalThis.location = {search: ''};
(0, eval)(readFileSync(new URL('./lazy_shaders.js', import.meta.url), 'utf8'));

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

refuse = true;
const said = [];
console.error = (text) => said.push(text);
gl.useProgram(make()[0]);
gl.beginTransformFeedback(0);
check(said.length === 1 && gr8Shaders.failed === 1, 'a program the browser refuses is reported');

globalThis.location.search = '?lazy_shaders=0';
const plain = new WebGL2RenderingContext();
gr8LazyShaders(plain);
check(!Object.hasOwn(plain, 'linkProgram'), '?lazy_shaders=0 leaves the context alone');
process.exit(failed ? 1 : 0);
