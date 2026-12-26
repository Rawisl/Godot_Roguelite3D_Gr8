// What the scripts that sculpt the lightning dragon share: vectors, distance fields turned into meshes (surface nets),
// tubes along curves (lofts), and the .glb they end in. +Z ahead, +Y up, metres.
const fs = require('fs');
const V = {
  add: (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]], sub: (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]],
  mul: (a, s) => [a[0] * s, a[1] * s, a[2] * s], dot: (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2],
  len: a => Math.hypot(a[0], a[1], a[2]), norm: a => { const l = Math.hypot(a[0], a[1], a[2]) || 1; return [a[0] / l, a[1] / l, a[2] / l]; },
  cross: (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]],
  lerp: (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t],
};
const clamp = (x, a, b) => Math.min(b, Math.max(a, x)), mix = (a, b, t) => a + (b - a) * t;
const smin = (a, b, k) => { const h = Math.max(k - Math.abs(a - b), 0) / k; return Math.min(a, b) - h * h * k * 0.25; };
const smax = (a, b, k) => -smin(-a, -b, k);
function mesh() { return { p: [], n: [], c: [], i: [] }; }
function vert(m, p, n, c) { m.p.push(...p); m.n.push(...n); m.c.push(...c); return m.p.length / 3 - 1; }
// Surface nets over a box, vertices pulled onto the surface, normals from the field.
function nets(f, lo, hi, step, colour) {
  const m = mesh(), n = [0, 1, 2].map(k => Math.ceil((hi[k] - lo[k]) / step) + 1), at = (i, j, k) => i + n[0] * (j + n[1] * k);
  const v = new Float32Array(n[0] * n[1] * n[2]);
  for (let k = 0; k < n[2]; k++) for (let j = 0; j < n[1]; j++) for (let i = 0; i < n[0]; i++) v[at(i, j, k)] = f([lo[0] + i * step, lo[1] + j * step, lo[2] + k * step]);
  const grad = p => { const e = step * 0.35; return V.norm([f([p[0] + e, p[1], p[2]]) - f([p[0] - e, p[1], p[2]]), f([p[0], p[1] + e, p[2]]) - f([p[0], p[1] - e, p[2]]), f([p[0], p[1], p[2] + e]) - f([p[0], p[1], p[2] - e])]); };
  const id = new Int32Array(v.length).fill(-1);
  for (let k = 0; k < n[2] - 1; k++) for (let j = 0; j < n[1] - 1; j++) for (let i = 0; i < n[0] - 1; i++) {
    let s = [0, 0, 0], c = 0; const g = (a, b, d) => v[at(i + a, j + b, k + d)];
    for (let a = 0; a < 2; a++) for (let b = 0; b < 2; b++) {
      for (const [x, y, w] of [[g(0, a, b), g(1, a, b), t => [t, a, b]], [g(a, 0, b), g(a, 1, b), t => [a, t, b]], [g(a, b, 0), g(a, b, 1), t => [a, b, t]]])
        if ((x < 0) !== (y < 0)) { s = V.add(s, w(x / (x - y))); c++; }
    }
    if (!c) continue;
    let p = [lo[0] + (i + s[0] / c) * step, lo[1] + (j + s[1] / c) * step, lo[2] + (k + s[2] / c) * step];
    for (let r = 0; r < 3; r++) p = V.sub(p, V.mul(grad(p), clamp(f(p), -step * 0.4, step * 0.4)));
    id[at(i, j, k)] = vert(m, p, grad(p), colour(p));
  }
  const quad = (a, b, c, d, flip) => flip ? m.i.push(a, c, b, a, d, c) : m.i.push(a, b, c, a, c, d);
  for (let k = 1; k < n[2] - 1; k++) for (let j = 1; j < n[1] - 1; j++) for (let i = 1; i < n[0] - 1; i++) {
    const o = v[at(i, j, k)] < 0;
    if (o !== (v[at(i + 1, j, k)] < 0)) quad(id[at(i, j - 1, k - 1)], id[at(i, j, k - 1)], id[at(i, j, k)], id[at(i, j - 1, k)], !o);
    if (o !== (v[at(i, j + 1, k)] < 0)) quad(id[at(i - 1, j, k - 1)], id[at(i, j, k - 1)], id[at(i, j, k)], id[at(i - 1, j, k)], o);
    if (o !== (v[at(i, j, k + 1)] < 0)) quad(id[at(i - 1, j - 1, k)], id[at(i, j - 1, k)], id[at(i, j, k)], id[at(i - 1, j, k)], !o);
  }
  return m;
}
// Colour: r how much it glows by itself, g how far it sways (0 root to 1 tip), b its own chance number, a 1 on the sculpted skin.
// A tube along points with a radius each, flattened by flat across `side`; ends in a point.
function loft(m, pts, radii, sides, flat, side, glow, sway, seed) {
  const rings = [];
  let across = V.norm(side);
  for (let i = 0; i < pts.length; i++) {
    const t = V.norm(V.sub(pts[Math.min(i + 1, pts.length - 1)], pts[Math.max(i - 1, 0)]));
    across = V.norm(V.sub(across, V.mul(t, V.dot(across, t)))); const up = V.cross(t, across);
    const ring = [], f = i / (pts.length - 1);
    for (let s = 0; s < sides; s++) {
      const a = 2 * Math.PI * s / sides, ca = Math.cos(a), sa = Math.sin(a);
      const o = V.add(V.mul(across, ca * radii[i]), V.mul(up, sa * radii[i] * flat));
      ring.push(vert(m, V.add(pts[i], o), V.norm(V.add(V.mul(across, ca * flat), V.mul(up, sa))), [mix(glow[0], glow[1], f), mix(sway[0], sway[1], f), seed, 0]));
    }
    rings.push(ring);
  }
  for (let i = 0; i + 1 < rings.length; i++) for (let s = 0; s < sides; s++) { const n = (s + 1) % sides; m.i.push(rings[i][s], rings[i][n], rings[i + 1][n], rings[i][s], rings[i + 1][n], rings[i + 1][s]); }
}
// Points on a curve through control points (Catmull-Rom).
function curve(c, n) {
  const out = [], g = i => c[clamp(i, 0, c.length - 1)];
  for (let i = 0; i < n; i++) { const u = i / (n - 1) * (c.length - 1), k = Math.min(Math.floor(u), c.length - 2), t = u - k, a = g(k - 1), b = g(k), d = g(k + 1), e = g(k + 2);
    out.push([0, 1, 2].map(x => 0.5 * (2 * b[x] + (d[x] - a[x]) * t + (2 * a[x] - 5 * b[x] + 4 * d[x] - e[x]) * t * t + (3 * b[x] - a[x] - 3 * d[x] + e[x]) * t * t * t))); }
  return out;
}
const taper = (n, r0, r1, belly = 0) => Array.from({ length: n }, (_, i) => { const f = i / (n - 1); return Math.max(mix(r0, r1, f) + belly * Math.sin(Math.PI * Math.min(f * 1.35, 1)), 0.002); });
// Writes the parts as nodes under one root into a .glb; places: node name -> where it stands. A part with t has UVs.
function write(file, root, parts, places = {}) {
  const bufs = [], views = [], acc = []; let off = 0;
  function push(arr, target) { const b = Buffer.from(arr.buffer); const pad = (4 - b.length % 4) % 4; views.push({ buffer: 0, byteOffset: off, byteLength: b.length, target }); bufs.push(b, Buffer.alloc(pad)); off += b.length + pad; return views.length - 1; }
  const nodes = [{ name: root, children: [] }], meshes = []; let total = 0;
  for (const [name, m] of Object.entries(parts)) {
    const p = new Float32Array(m.p), lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9]; for (let i = 0; i < p.length; i++) { lo[i % 3] = Math.min(lo[i % 3], p[i]); hi[i % 3] = Math.max(hi[i % 3], p[i]); }
    const A = (v, type, n, ct, extra) => { acc.push({ bufferView: v, componentType: ct, count: n, type, ...extra }); return acc.length - 1; };
    const n = p.length / 3, c = new Uint8Array(m.c.map(x => Math.round(clamp(x, 0, 1) * 255)));
    const prim = { attributes: { POSITION: A(push(p, 34962), 'VEC3', n, 5126, { min: lo.map(Math.fround), max: hi.map(Math.fround) }), NORMAL: A(push(new Float32Array(m.n), 34962), 'VEC3', n, 5126), COLOR_0: A(push(c, 34962), 'VEC4', n, 5121, { normalized: true }) }, indices: A(push(new Uint32Array(m.i), 34963), 'SCALAR', m.i.length, 5125) };
    if (m.t) prim.attributes.TEXCOORD_0 = A(push(new Float32Array(m.t), 34962), 'VEC2', n, 5126);
    meshes.push({ name, primitives: [prim] }); const node = { name, mesh: meshes.length - 1 }; if (places[name]) node.translation = places[name]; nodes.push(node); nodes[0].children.push(nodes.length - 1);
    total += m.i.length / 3; console.log(name, 'verts', n, 'tris', m.i.length / 3, 'box', lo.map(x => x.toFixed(2)).join(','), hi.map(x => x.toFixed(2)).join(','));
  }
  console.log('tris', total);
  const js = JSON.stringify({ asset: { version: '2.0', generator: 'sculpt.js' }, scene: 0, scenes: [{ nodes: [0] }], nodes, meshes, accessors: acc, bufferViews: views, buffers: [{ byteLength: off }] });
  const jb = Buffer.from(js + ' '.repeat((4 - Buffer.byteLength(js) % 4) % 4)), bin = Buffer.concat(bufs), h = Buffer.alloc(12), j0 = Buffer.alloc(8), b0 = Buffer.alloc(8);
  h.writeUInt32LE(0x46546C67, 0); h.writeUInt32LE(2, 4); h.writeUInt32LE(28 + jb.length + bin.length, 8); j0.writeUInt32LE(jb.length, 0); j0.writeUInt32LE(0x4E4F534A, 4); b0.writeUInt32LE(bin.length, 0); b0.writeUInt32LE(0x004E4942, 4);
  fs.writeFileSync(file, Buffer.concat([h, j0, jb, b0, bin]));
}

module.exports = { V, clamp, mix, smin, smax, mesh, vert, nets, loft, curve, taper, write };
