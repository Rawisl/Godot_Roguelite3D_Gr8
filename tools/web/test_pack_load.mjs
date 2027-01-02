// Checks the loading patches of patch_web_build.py on a real build:
//
//     node tools/web/test_pack_load.mjs <patched build folder>/index.js
//
// The page's own Preloader has to hand over every byte, hold one buffer only, and try a broken download again;
// the file system has to keep the buffer it is given. The end of a text is found where the engine found it.
import {readFileSync} from 'node:fs';

const source = readFileSync(process.argv[2], 'utf8');
let failed = 0;
const check = (ok, what) => { console.log((ok ? 'PASS ' : 'FAIL ') + what); failed += ok ? 0 : 1; };

const from = source.indexOf('const Preloader =');
const to = source.indexOf('\n};', from) + 3;
const Preloader = new Function(source.slice(from, to) + '\nreturn Preloader;')();
globalThis.requestAnimationFrame = () => {};

const PIECE = 65536;
const data = new Uint8Array(20 * PIECE + 123).map((_, i) => (i * 31 + (i >> 8)) & 255);
// A download of the data in pieces; with failAt it breaks there.
const answer = (failAt = Infinity) => {
	let at = 0;
	return new Response(new ReadableStream({
		pull(controller) {
			if (at >= failAt) {
				controller.error(new Error('connection lost'));
			} else if (at >= data.length) {
				controller.close();
			} else {
				controller.enqueue(data.slice(at, at += PIECE));
			}
		},
	}));
};
const same = (buffer) => buffer instanceof ArrayBuffer && Buffer.compare(Buffer.from(buffer), Buffer.from(data)) === 0;
const load = async (size, answers) => {
	const asked = answers.length;
	globalThis.fetch = async () => answers.shift();
	const preloader = new Preloader();
	await preloader.preload('index.pck', 'index.pck', size);
	return {file: preloader.preloadedFiles[0], tries: asked - answers.length};
};

for (const [name, size] of [['the right size', data.length], ['a size too small', 1000], ['a size too large', data.length * 2], ['no size', 0]]) {
	const {file} = await load(size, [answer()]);
	check(file.path === 'index.pck' && same(file.buffer), `the pack comes whole with ${name}`);
}
const again = await load(data.length, [answer(5 * PIECE), answer()]);
check(again.tries === 2 && same(again.file.buffer), 'a broken download is tried again and comes whole');

const joined = Response.prototype.arrayBuffer;
Response.prototype.arrayBuffer = () => { throw new Error('joined from pieces'); };
check(same((await load(data.length, [answer()])).file.buffer), 'the pack is not joined from pieces');
Response.prototype.arrayBuffer = joined;

const copy = source.match(/copy_to_fs:(function\(path,buffer\)\{.*?\}\)\})\};var GodotOS/s);
check(copy !== null, 'copy_to_fs is where it was');
if (copy) {
	let call = null;
	new Function('FS', 'GodotFS', `return ${copy[1]}`)({stat() {}, writeFile: (...args) => { call = args; }}, {})('/a/index.pck', data.buffer);
	check(call[1].buffer === data.buffer && call[2]?.canOwn === true, 'the file system is given the buffer to keep');
}
check(/if\(canOwn\)\{node\.contents=buffer\.subarray\(/.test(source), 'the file system keeps such a buffer without a copy');

const finder = source.match(/findStringEnd=(\(heapOrArray.*?return idx\});/s);
check(finder !== null && finder[1].includes('indexOf'), 'the browser looks for the end of a text');
if (finder) {
	const end = new Function(`return ${finder[1]}`)();
	const text = Uint8Array.from([65, 66, 67, 0, 68, 69]);
	const ends = [end(text, 0), end(text, 3), end(text, 4), end(text, 9), end(text, 0, 2), end(text, 0, 5), end(text, 0, 5, true), end([65, 0], 0)];
	check(ends.join() === '3,3,6,9,2,3,5,1', 'and finds it where the engine did');
}

check(/overGrownHeapSize=cutDown===1&&oldSize<352321536\?352321536:/.test(source), 'the memory grows once at the start');
check(source.includes('globalThis.gr8KeepSounds='), 'decoded sounds can be let go of');

// A pack put away: its bytes leave the file, come back when it is asked for, and at once when somebody reads it.
const page = readFileSync(process.argv[2].replace(/index\.js$/, 'index.html'), 'utf8');
const start = page.indexOf('window.gr8Packs = (function');
const ending = '\n}());';
const pageWindow = {};
const node = {contents: null, usedBytes: data.length};
globalThis.gr8FS = {lookupPath: (path) => { check(path === '/level_packs/cave.pck', 'the pack is found by its path'); return {node}; }};
// A blob whose bytes the stand-in for a waiting request can read.
class TestBlob {
	constructor(parts) { this.bytes = Uint8Array.from(parts[0]); this.size = this.bytes.length; }
	slice(from, to) { return new TestBlob([this.bytes.subarray(from, to)]); }
	async arrayBuffer() { return this.bytes.slice().buffer; }
}
const urls = new Map();
const pageURL = {createObjectURL: (blob) => { urls.set('blob:' + urls.size, blob); return 'blob:' + (urls.size - 1); }, revokeObjectURL() {}};
class TestRequest {
	open(method, url, later) { this.blob = urls.get(url); this.waits = later === false; }
	overrideMimeType() {}
	// As the browser does with x-user-defined: bytes from 128 on lie in a private range.
	send() { this.responseText = this.waits ? Array.from(this.blob.bytes, (b) => String.fromCharCode(b > 127 ? 0xF700 + b : b)).join('') : ''; }
}
const quiet = {warn() {}};
new Function('window', 'engine', 'Blob', 'URL', 'XMLHttpRequest', 'console', 'fetch', page.slice(start, page.indexOf(ending, start) + ending.length))(
	pageWindow, {copyToFS: (path, buffer) => { node.contents = new Uint8Array(buffer); }}, TestBlob, pageURL, TestRequest, quiet, async () => answer());
const packs = pageWindow.gr8Packs;
const soon = () => new Promise((resolve) => setTimeout(resolve, 20));
const isPut = () => 'get' in Object.getOwnPropertyDescriptor(node, 'contents');
const isWhole = () => !isPut() && same(node.contents.slice().buffer);
packs.start('cave', 'cave.pck', data.length);
check(packs.rest('cave') === false, 'a pack on its way is not put away');
await soon();
check(packs.rest('cave') === false, 'nor one the game has not opened');
packs.open('cave');
check(packs.rest('cave') && isPut() && packs.rest('cave') === false, 'an opened one is, once');
packs.start('cave', 'cave.pck', data.length);
check(packs.state('cave').startsWith('coming'), 'asked for, it is on its way');
await soon();
check(packs.state('cave').startsWith('here') && isWhole(), 'and comes back whole');
packs.rest('cave');
check(same(node.contents.slice().buffer) && isWhole(), 'whoever reads it while it is away gets it whole at once');
packs.start('cave', 'cave.pck', data.length);
check(packs.state('cave').startsWith('here'), 'and it counts as here then');
process.exit(failed ? 1 : 0);
