// Sculpts the lightning dragon's head: distance fields for skull and jaw, lofts for horns, mane, teeth, whiskers.
// Writes a .glb with nodes Skull, Jaw, Eyes, Mane, Whiskers.
// Run from the project folder: node tools/thunder_dragon/sculpt_head.js art/vfx/thunder_sword/thunder_dragon.glb [cell size]
const { V, clamp, mix, smin, smax, mesh, nets, loft, curve, taper, write } = require('./shapes.js');
const ell = (p, c, r) => { const q = [(p[0] - c[0]) / r[0], (p[1] - c[1]) / r[1], (p[2] - c[2]) / r[2]]; const l = V.len(q); const g = V.len([q[0] / r[0], q[1] / r[1], q[2] / r[2]]); return g < 1e-9 ? -Math.min(...r) : l * (l - 1) / g; };
const cone = (p, a, b, ra, rb) => { const ba = V.sub(b, a), pa = V.sub(p, a); const h = clamp(V.dot(pa, ba) / V.dot(ba, ba), 0, 1); return V.len(V.sub(pa, V.mul(ba, h))) - mix(ra, rb, h); };
// A beam along z whose half width, top and bottom are read off a table [z, half width, bottom y, top y], rounded by r.
function beam(p, t, r) {
  let i = 0; while (i < t.length - 2 && p[2] > t[i + 1][0]) i++;
  const f = clamp((p[2] - t[i][0]) / (t[i + 1][0] - t[i][0]), 0, 1);
  const w = mix(t[i][1], t[i + 1][1], f), lo = mix(t[i][2], t[i + 1][2], f), hi = mix(t[i][3], t[i + 1][3], f);
  const z0 = t[0][0], z1 = t[t.length - 1][0];
  // Narrower to the top, so the nose has a ridge.
  const up = clamp((p[1] - lo) / (hi - lo), 0, 1), ww = w * mix(1.0, 0.62, up * up);
  const d = [Math.abs(p[0]) - ww + r, Math.abs(p[1] - (lo + hi) / 2) - (hi - lo) / 2 + r, Math.abs(p[2] - (z0 + z1) / 2) - (z1 - z0) / 2 + r];
  return (V.len([Math.max(d[0], 0), Math.max(d[1], 0), Math.max(d[2], 0)]) + Math.min(Math.max(...d), 0) - r) * 0.9;
}
const S = p => [Math.abs(p[0]), p[1], p[2]];

function skull(q) {
  const p = S(q);
  let d = ell(p, [0, 0.20, -0.10], [0.40, 0.36, 0.56]);
  d = smin(d, ell(p, [0, 0.12, -0.62], [0.34, 0.36, 0.45]), 0.15);           // nape
  d = smin(d, beam(p, [[0.05, 0.33, 0.0, 0.46], [0.45, 0.27, 0.03, 0.37], [0.85, 0.225, 0.09, 0.33], [1.22, 0.235, 0.15, 0.42], [1.42, 0.19, 0.17, 0.41]], 0.08), 0.12);
  d = smin(d, ell(p, [0.115, 0.40, 1.27], [0.125, 0.10, 0.15]), 0.05);        // nostril bulbs
  d = smin(d, ell(p, [0, 0.44, 1.18], [0.09, 0.09, 0.12]), 0.05);
  d = smin(d, cone(p, [0.12, 0.17, 1.40], [0.235, 0.14, 0.95], 0.045, 0.05), 0.04); // upper lip roll
  d = smin(d, cone(p, [0.235, 0.14, 0.95], [0.30, 0.02, 0.40], 0.05, 0.06), 0.05);
  d = smin(d, cone(p, [0.30, 0.02, 0.40], [0.40, -0.10, 0.02], 0.06, 0.09), 0.06);  // corner of the mouth
  d = smin(d, ell(p, [0.33, 0.02, -0.12], [0.17, 0.21, 0.26]), 0.08);         // cheek
  d = smin(d, cone(p, [0.12, 0.42, 0.66], [0.29, 0.54, 0.30], 0.065, 0.115), 0.06);  // brow
  d = smin(d, cone(p, [0.29, 0.54, 0.30], [0.41, 0.62, -0.12], 0.115, 0.07), 0.06);
  d = smin(d, cone(p, [0, 0.36, 1.02], [0, 0.52, 0.20], 0.06, 0.09), 0.10);        // ridge of the nose
  d = smax(d, -ell(p, [0.335, 0.335, 0.40], [0.12, 0.10, 0.16]), 0.05);       // eye socket
  d = smax(d, -ell(p, [0.17, 0.42, 1.38], [0.055, 0.04, 0.07]), 0.03);        // nostril
  d = smax(d, -ell(p, [0, -0.03, 0.75], [0.175, 0.17, 0.70]), 0.05);          // roof of the mouth
  return d;
}
// The jaw in its own space: the hinge is at the origin, closed.
const BROAD = 1.2;
const HINGE = [0, -0.06, -0.02];
function jaw(q) {
  const p = S(q);
  let d = beam(p, [[-0.12, 0.30, -0.24, 0.06], [0.35, 0.255, -0.20, -0.01], [0.80, 0.19, -0.13, 0.03], [1.12, 0.175, -0.10, 0.09], [1.27, 0.13, -0.05, 0.10]], 0.07);
  d = smin(d, ell(p, [0.27, -0.06, -0.02], [0.14, 0.17, 0.22]), 0.08);
  d = smin(d, ell(p, [0, -0.13, 1.12], [0.12, 0.09, 0.14]), 0.06);            // chin
  d = smin(d, cone(p, [0.11, 0.08, 1.22], [0.185, 0.03, 0.80], 0.04, 0.045), 0.03); // lip
  d = smin(d, cone(p, [0.185, 0.03, 0.80], [0.27, 0.02, 0.25], 0.045, 0.06), 0.04);
  d = smax(d, -ell(p, [0, 0.13, 0.62], [0.135, 0.15, 0.62]), 0.05);           // floor of the mouth
  return d;
}

let rs = 11; const rnd = () => (rs = (rs * 16807) % 2147483647) / 2147483647;
const both = (pts, f) => { f(pts, 1); f(pts.map(p => [-p[0], p[1], p[2]]), -1); };

const plain = () => [0, 0, 0, 1];
const parts = {};
parts.Skull = nets(skull, [-0.68, -0.40, -1.15], [0.68, 0.78, 1.56], +process.argv[3] || 0.058, plain);
parts.Jaw = nets(jaw, [-0.52, -0.42, -0.34], [0.52, 0.30, 1.42], +process.argv[3] || 0.058, plain);

// Teeth: in the skull's and the jaw's own meshes, bright.
function tooth(m, at, way, len, r) { loft(m, curve([at, V.add(at, V.mul(way, len * 0.55)), V.add(V.add(at, V.mul(way, len)), [0, 0, -len * 0.18])], 4), taper(4, r, 0.002), 5, 1, [1, 0, 0], [0.62, 0.9], [0, 0], 0.5); }
for (const s of [1, -1]) {
  tooth(parts.Skull, [s * 0.145, 0.17, 1.33], V.norm([s * 0.10, -1, 0.12]), 0.40, 0.066);
  tooth(parts.Skull, [s * 0.055, 0.17, 1.39], [0, -1, 0.05], 0.13, 0.03);
  [[0.21, 0.16, 1.08, 0.15], [0.235, 0.12, 0.92, 0.17], [0.25, 0.09, 0.76, 0.14], [0.27, 0.06, 0.61, 0.15], [0.285, 0.03, 0.46, 0.11]].forEach(t => tooth(parts.Skull, [s * t[0], t[1], t[2]], V.norm([s * 0.05, -1, 0]), t[3], 0.042));
  tooth(parts.Jaw, [s * 0.115, 0.08, 1.18], V.norm([s * 0.16, 1, 0.10]), 0.33, 0.058);
  [[0.165, 0.06, 0.98, 0.13], [0.18, 0.04, 0.83, 0.12], [0.195, 0.03, 0.67, 0.13], [0.215, 0.02, 0.51, 0.10]].forEach(t => tooth(parts.Jaw, [s * t[0], t[1], t[2]], V.norm([s * 0.05, 1, 0]), t[3], 0.038));
}
// Tongue.
loft(parts.Jaw, curve([[0, -0.02, 0.10], [0, 0.02, 0.45], [0, 0.03, 0.85], [0, 0.13, 1.12]], 8), taper(8, 0.10, 0.012, 0.02), 6, 0.35, [1, 0, 0], [0.45, 0.75], [0, 0], 0.3);

// Antlers, like a stag's, swept back.
both([[0.20, 0.50, -0.02], [0.27, 0.78, -0.22], [0.33, 0.98, -0.62], [0.44, 1.12, -1.08], [0.47, 1.36, -1.46]], (c, s) => {
  loft(parts.Skull, curve(c, 11), taper(11, 0.135, 0.012), 7, 1, [1, 0, 0], [0.45, 0.95], [0, 0], 0.7);
  loft(parts.Skull, curve([[s * 0.28, 0.80, -0.26], [s * 0.35, 1.04, -0.20], [s * 0.38, 1.27, -0.34]], 6), taper(6, 0.09, 0.008), 6, 1, [1, 0, 0], [0.6, 0.95], [0, 0], 0.7);
  loft(parts.Skull, curve([[s * 0.36, 1.02, -0.74], [s * 0.52, 1.06, -0.98], [s * 0.66, 1.02, -1.30]], 6), taper(6, 0.085, 0.008), 6, 1, [1, 0, 0], [0.6, 0.95], [0, 0], 0.7);
  loft(parts.Skull, curve([[s * 0.40, 1.08, -0.94], [s * 0.42, 1.33, -1.02], [s * 0.42, 1.54, -1.22]], 6), taper(6, 0.078, 0.008), 6, 1, [1, 0, 0], [0.6, 0.95], [0, 0], 0.7);
});
// Ears.
both([[0.36, 0.40, -0.16], [0.56, 0.46, -0.34], [0.72, 0.44, -0.66]], c => loft(parts.Skull, curve(c, 7), taper(7, 0.05, 0.004, 0.06), 6, 0.4, [0, 1, 0], [0.05, 0.5], [0, 0.25], 0.4));
// Fins of the cheek, swept back like flames.
[[[0.42, 0.10, -0.12], [0.62, 0.10, -0.42], [0.70, 0.20, -0.84], 0.085], [[0.42, -0.04, -0.12], [0.62, -0.10, -0.40], [0.74, -0.08, -0.80], 0.08], [[0.38, -0.16, -0.08], [0.54, -0.28, -0.30], [0.62, -0.36, -0.62], 0.07]].forEach((f, i) =>
  both(f.slice(0, 3), c => loft(parts.Skull, curve(c, 7), taper(7, f[3], 0.004, 0.02), 6, 0.38, [0, 1, 0], [0.05, 0.6], [0, 0.3], 0.2 + i * 0.2)));
// Brows: three flames each side.
[[[0.22, 0.52, 0.42], [0.34, 0.68, 0.20], [0.44, 0.88, -0.20], 0.095], [[0.30, 0.53, 0.26], [0.46, 0.64, 0.02], [0.60, 0.74, -0.40], 0.09], [[0.14, 0.47, 0.58], [0.22, 0.60, 0.44], [0.28, 0.78, 0.10], 0.07]].forEach((f, i) =>
  both(f.slice(0, 3), c => loft(parts.Skull, curve(c, 6), taper(6, f[3], 0.004, 0.012), 6, 0.55, [1, 0, 0], [0.15, 0.7], [0, 0.2], 0.1 + i * 0.3)));

// The mane: locks from a collar round the back of the head, laid back and a little up, each with a wave in it.
parts.Mane = mesh();
const locks = (count, ring, back, length, width, lift) => {
  for (let i = 0; i < count; i++) {
    const a = mix(-0.80, 0.80, count > 1 ? i / (count - 1) : 0.5) * Math.PI, sx = Math.sin(a), cy = Math.cos(a);
    const root = [sx * ring[0], 0.14 + cy * ring[1], back + 0.10 * (1 - Math.abs(sx))];
    const L = length * (0.8 + rnd() * 0.45) * (0.72 + 0.28 * (cy * 0.5 + 0.5)), w = (rnd() - 0.5) * 0.5;
    const o = [sx * 0.62, cy * 0.62 + lift, 0];
    const c = [root, V.add(root, [o[0] * L * 0.42, o[1] * L * 0.42, -L * 0.30]), V.add(root, [o[0] * L * 0.52 + w * 0.10, o[1] * L * 0.52 + w * 0.12, -L * 0.70]), V.add(root, [o[0] * L * 0.66 - w * 0.12, o[1] * L * 0.74 + 0.05, -L * 1.06])];
    loft(parts.Mane, curve(c, 8), taper(8, width * 0.75, 0.004, width * 0.7), 5, 0.4, [cy, -sx, 0], [0.0, 1.0], [0.05, 1], rnd());
  }
};
locks(15, [0.36, 0.36], -0.42, 1.05, 0.105, 0.10);
locks(13, [0.33, 0.35], -0.70, 1.30, 0.115, 0.05);
locks(9, [0.27, 0.29], -0.95, 1.45, 0.12, 0.0);
// Beard, on the jaw: from the chin forward and down, as on the temple dragons.
[[0, 1.14, 0.42], [0.075, 1.06, 0.38], [-0.075, 1.06, 0.38], [0.13, 0.90, 0.32], [-0.13, 0.90, 0.32], [0.17, 0.70, 0.27], [-0.17, 0.70, 0.27], [0.20, 0.48, 0.24], [-0.20, 0.48, 0.24]].forEach((b, i) =>
  loft(parts.Jaw, curve([[b[0], -0.14, b[1]], [b[0] * 1.25, -0.14 - b[2] * 0.55, b[1] - 0.03], [b[0] * 1.5, -0.16 - b[2] * 0.95, b[1] - b[2] * 0.62]], 6), taper(6, 0.06, 0.004, 0.02), 5, 0.6, [1, 0, 0], [0.05, 0.9], [0, 0.55], i / 9));
// Whiskers.
parts.Whiskers = mesh();
both([[0.20, 0.30, 1.30], [0.46, 0.36, 1.42], [0.76, 0.22, 1.20], [0.96, 0.10, 0.62], [1.10, 0.24, -0.08], [1.26, 0.30, -0.80]], (c, s) => loft(parts.Whiskers, curve(c, 22), taper(22, 0.052, 0.006), 5, 1, [0, 1, 0], [0.45, 1], [0, 1], s > 0 ? 0.2 : 0.7));
// Eyes, slanted.
parts.Eyes = mesh();
for (const s of [1, -1]) {
  const e = nets(p => { const q = [p[0] - s * 0.285, p[1] - 0.335 - 0.22 * (0.39 - p[2]), p[2] - 0.39]; return ell(q, [0, 0, 0], [0.085, 0.08, 0.15]); }, [s * 0.285 - 0.14, 0.18, 0.20], [s * 0.285 + 0.14, 0.48, 0.58], 0.035, () => [1, 0, 0, 0]);
  const o = parts.Eyes.p.length / 3; parts.Eyes.p.push(...e.p); parts.Eyes.n.push(...e.n); parts.Eyes.c.push(...e.c); parts.Eyes.i.push(...e.i.map(x => x + o));
}

for (const m of Object.values(parts)) for (let i = 0; i < m.p.length; i += 3) { m.p[i] *= BROAD; const n = V.norm([m.n[i] / BROAD, m.n[i + 1], m.n[i + 2]]); m.n[i] = n[0]; m.n[i + 1] = n[1]; m.n[i + 2] = n[2]; }
write(process.argv[2], 'DragonHead', parts, { Jaw: HINGE });
