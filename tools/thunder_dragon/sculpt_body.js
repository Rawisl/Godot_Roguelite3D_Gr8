// Sculpts the lightning dragon's body, laid out straight behind the head: the trunk with its fins, four legs with
// claws, and a tail that ends in a tuft. Writes a .glb with one node, Body, of LENGTH metres and the tuft behind it.
// The shader (thunder_sword_dragon_body.gdshader) bends it along the way the dragon flew. For that every vertex says in
// UV.x how many metres behind the head the place of the spine is that carries it: its own for the trunk, the root's
// for a leg, so legs do not stretch in a bend. UV.y runs round the trunk, 0 and 1 on the back, 0.5 on the belly.
// Colours as on the head; A is 1 on the trunk, 0.5 on the skin of the legs, 0 on hair, fins and claws.
// Run from the project folder: node tools/thunder_dragon/sculpt_body.js art/vfx/thunder_sword/thunder_dragon_body.glb
const { V, clamp, mix, mesh, vert, loft, curve, taper, write } = require('./shapes.js');
const LENGTH = 17.2;
// Metres behind the head, half width, half height.
const TRUNK = [[0, 0.30, 0.31], [0.5, 0.29, 0.31], [1.1, 0.27, 0.30], [2.1, 0.33, 0.37], [3.2, 0.39, 0.43], [5.5, 0.41, 0.45], [8.0, 0.40, 0.43], [10.4, 0.36, 0.39], [11.6, 0.33, 0.36], [13.2, 0.23, 0.26], [14.8, 0.15, 0.17], [16.3, 0.085, 0.10], [LENGTH, 0.035, 0.04]];
const AROUND = 16, STEP = 0.18;
let rs = 7; const rnd = () => (rs = (rs * 16807) % 2147483647) / 2147483647;

function trunk(d) {
  let i = 0; while (i < TRUNK.length - 2 && d > TRUNK[i + 1][0]) i++;
  const a = TRUNK[i], b = TRUNK[i + 1], f = clamp((d - a[0]) / (b[0] - a[0]), 0, 1), s = f * f * (3 - 2 * f);
  return [mix(a[1], b[1], s), mix(a[2], b[2], s)];
}
const m = mesh(); m.t = [];
// Everything added since the last call is carried by the spine at root metres, or each vertex by the spine beside it.
function carried(root) { for (let k = m.t.length / 2; k < m.p.length / 3; k++) m.t.push(root === undefined ? Math.max(-m.p[k * 3 + 2], 0) : root, 0); }

// The trunk: rings, egg-shaped, flat on the belly, with a low ridge along the back.
const rings = Math.round(LENGTH / STEP);
for (let i = 0; i <= rings; i++) {
  const d = LENGTH * i / rings, [w, h] = trunk(d);
  const at = a => { const s = Math.sin(a), c = Math.cos(a); return [s * w, c * h * (c < 0 ? 0.86 : 1.0) + Math.exp(-s * s * 26) * (c > 0 ? 0.05 * h / 0.4 : 0), -d]; };
  for (let k = 0; k <= AROUND; k++) {
    const a = 2 * Math.PI * k / AROUND, e = 0.02, t = V.sub(at(a + e), at(a - e)), [w1] = trunk(d + 0.05), [w0] = trunk(d - 0.05);
    const out = V.norm(V.cross([0, 0, -1], t)), way = V.dot(out, at(a)) < 0 ? V.mul(out, -1) : out;
    vert(m, at(a), V.norm(V.add(way, [0, 0, (w1 - w0) / 0.1])), [0, 0, 0.5, 1]);
    m.t.push(d, k / AROUND);
  }
}
for (let i = 0; i < rings; i++) for (let k = 0; k < AROUND; k++) { const a = i * (AROUND + 1) + k, b = a + AROUND + 1; m.i.push(a, b + 1, b, a, a + 1, b + 1); }

// Fins along the back, like flames laid back; tallest over the shoulders.
for (let d = 0.35, i = 0; d < LENGTH - 0.25; i++) {
  const [w, h] = trunk(d), tall = (0.20 + h * 0.75) * (i % 2 ? 0.86 : 1.0);
  loft(m, curve([[0, h * 0.86, -d + 0.05], [0, h + tall * 0.50, -d - tall * 0.30], [0, h + tall * 0.86, -d - tall * 0.95], [0, h + tall * 0.95, -d - tall * 1.55]], 7), taper(7, tall * 0.34, 0.004, tall * 0.06), 6, 0.24, [0, 0, 1], [0.03, 0.75], [0, 0.35], (i * 0.37) % 1);
  carried();
  d += 0.17 + h * 0.42;
}
// Legs. A joint list from the shoulder to the wrist, then four claws that spread from there.
function leg(d, joints, thick, claws, reach) {
  for (const s of [1, -1]) {
    const pts = joints.map(j => [j[0] * s, j[1], j[2] - d]);
    loft(m, curve(pts, 12), Array.from({ length: 12 }, (_, i) => mix(thick, thick * 0.42, Math.pow(i / 11, 0.7)) + 0.035 * Math.exp(-Math.pow((i / 11 - 0.52) * 7, 2))), 8, 0.9, [0, 1, 0], [0, 0], [0, 0.12], 0.5);
    for (let k = m.c.length - 12 * 8 * 4 + 3; k < m.c.length; k += 4) m.c[k] = 0.5;
    const wrist = pts[pts.length - 1];
    claws.forEach((c, i) => {
      const way = V.norm([c[0] * s, c[1], c[2]]), side = V.norm(V.cross(way, [0, 1, 0]));
      const down = V.norm(V.cross(side, way)), hook = V.mul(down, down[1] > 0 ? -1 : 1);
      loft(m, curve([wrist, V.add(V.add(wrist, V.mul(way, reach * 0.45)), V.mul(hook, -reach * 0.16)), V.add(V.add(wrist, V.mul(way, reach * 0.92)), V.mul(hook, reach * 0.10)), V.add(V.add(wrist, V.mul(way, reach * 1.12)), V.mul(hook, reach * 0.44))], 8),
        taper(8, thick * 0.46, 0.004, 0.006), 6, 1, [0, 1, 0], [0.0, 1.0], [0.12, 0.12], 0.3 + i * 0.1);
    });
    // Flames of hair behind the elbow.
    const elbow = pts[Math.floor(pts.length / 2)];
    [[0.34, 0.10, -0.62], [0.16, 0.30, -0.70], [0.30, -0.12, -0.52]].forEach((h, i) => loft(m, curve([elbow, V.add(elbow, [h[0] * s * 0.55, h[1] * 0.8, h[2] * 0.42]), V.add(elbow, [h[0] * s * 0.8, h[1] * 1.0, h[2]])], 6), taper(6, 0.075, 0.004, 0.02), 5, 0.45, [0, 1, 0], [0.05, 0.85], [0.05, 0.8], rnd()));
    carried(d);
  }
}
// The front ones reach ahead with open claws, the hind ones trail.
leg(3.3, [[0.10, -0.08, 0.02], [0.56, -0.24, -0.34], [0.72, -0.44, 0.06], [0.76, -0.52, 0.34]], 0.17, [[0.05, -0.35, 1], [0.55, -0.30, 0.85], [-0.45, -0.35, 0.85], [0.35, -0.55, -0.75]], 0.36);
leg(10.9, [[0.08, -0.06, 0.03], [0.58, -0.26, 0.20], [0.70, -0.38, -0.34], [0.66, -0.34, -0.78]], 0.165, [[0.10, -0.25, -1], [0.55, -0.25, -0.85], [-0.40, -0.25, -0.85], [0.45, -0.75, 0.35]], 0.34);
// Hair where the head's mane ends, laid back along the neck.
for (let i = 0; i < 16; i++) {
  const row = Math.floor(i / 8), a = mix(-0.62, 0.62, (i % 8) / 7) * Math.PI, d = 0.25 + row * 0.42, [w, h] = trunk(d), sx = Math.sin(a), cy = Math.cos(a), L = 0.85 + rnd() * 0.5;
  const root = [sx * w * 0.8, cy * h * 0.8, -d];
  loft(m, curve([root, V.add(root, [sx * 0.20, cy * 0.20, -L * 0.30]), V.add(root, [sx * 0.24 + (rnd() - 0.5) * 0.12, cy * 0.24 + 0.03, -L * 0.72]), V.add(root, [sx * 0.34, cy * 0.36 + 0.05, -L])], 7), taper(7, 0.06, 0.004, 0.05), 5, 0.4, [cy, -sx, 0], [0, 0.9], [0.05, 0.8], rnd());
  carried();
}
// The tuft of the tail: a fan of flames, upright like the tail of a fish.
for (let i = 0; i < 11; i++) {
  const up = mix(-1, 1, i / 10), L = 1.35 - Math.abs(up) * 0.45 + rnd() * 0.12, out = (rnd() - 0.5) * 0.24, root = [0, up * 0.03, -LENGTH + 0.16 + Math.abs(up) * 0.10];
  loft(m, curve([root, V.add(root, [out * 0.5, up * 0.22, -L * 0.28]), V.add(root, [out, up * 0.44, -L * 0.64]), V.add(root, [out * 0.6, up * 0.50 + 0.06, -L])], 8), taper(8, 0.05, 0.004, 0.075), 5, 0.4, [0, 0, 1], [0.05, 1.0], [0.05, 0.75], rnd());
  carried();
}
write(process.argv[2], 'DragonBody', { Body: m });
