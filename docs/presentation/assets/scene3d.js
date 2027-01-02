// Two real-time 3D scenes for the deck: the cover (fox vs bulwark built from particles,
// frozen at the best frame of the fight) and the team slide (five heroes walking in, turning to face you).
// If WebGL or the module fails, the slides keep their video / sprite fallbacks.
(function () {
"use strict";
const THREE = window.THREE;
const { GLTFLoader } = THREE;

const loader = new GLTFLoader();
// models come from assets/models.js, because a page opened from disk may not fetch files
const read = (url) => {
  const data = (window.DECK_MODELS || {})[url.split('/').pop().replace(/\.glb$/, '')];
  if (!data) return loader.loadAsync(url);
  const bin = atob(data);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return loader.parseAsync(bytes.buffer, '');
};
const load = (url) => read(url).then(async (gltf) => {
  // the exporter marks some nodes hidden with KHR_node_visibility, which this loader does not read
  const nodes = (gltf.parser.json.nodes || []);
  for (let i = 0; i < nodes.length; i++) {
    const ext = nodes[i].extensions && nodes[i].extensions.KHR_node_visibility;
    if (ext && ext.visible === false) (await gltf.parser.getDependency('node', i)).visible = false;
  }
  return gltf;
});

// pixel counts of what a canvas shows right now (a quick way to check a scene drew something sensible)
function probe(renderer, scene, camera, canvas) {
  renderer.render(scene, camera);
  const w = 320, h = 180;
  const c = document.createElement('canvas');
  c.width = w; c.height = h;
  const g = c.getContext('2d');
  g.drawImage(canvas, 0, 0, w, h);
  const d = g.getImageData(0, 0, w, h).data;
  const cols = new Array(8).fill(0);
  let lit = 0, warm = 0, cool = 0;
  for (let i = 0; i < d.length; i += 4) {
    if (d[i + 3] > 20 && d[i] + d[i + 1] + d[i + 2] > 120) {
      lit++;
      cols[Math.floor(((i / 4) % w) / (w / 8))]++;
      if (d[i] > d[i + 2] + 30) warm++; else if (d[i + 2] > d[i] + 30) cool++;
    }
  }
  return { lit, warm, cool, cols };
}
const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

// ---------------------------------------------------------------------------------------------
// Shared: draw only while the slide is on screen
// ---------------------------------------------------------------------------------------------
function whenActive(section, onChange) {
  const check = () => onChange(section.classList.contains('is-active'));
  new MutationObserver(check).observe(section, { attributes: true, attributeFilter: ['class'] });
  check();
}

function stageScale(canvas) {
  const w = canvas.clientWidth || 1280;
  return canvas.getBoundingClientRect().width / w || 1;
}

function makeRenderer(canvas, alpha) {
  const renderer = new THREE.WebGLRenderer({ canvas, alpha, antialias: true, powerPreference: 'high-performance' });
  renderer.setClearColor(0x000000, 0);
  return renderer;
}

function fit(renderer, canvas, camera, state) {
  const k = Math.min(2, stageScale(canvas) * (window.devicePixelRatio || 1));
  if (Math.abs(k - state.k) < 0.01) return;
  state.k = k;
  renderer.setPixelRatio(k);
  renderer.setSize(canvas.clientWidth, canvas.clientHeight, false);
  camera.aspect = canvas.clientWidth / canvas.clientHeight;
  camera.updateProjectionMatrix();
  state.onFit && state.onFit();
}

// ---------------------------------------------------------------------------------------------
// Team slide: five real models, same march / turn / name-plate timing as the CSS version
// ---------------------------------------------------------------------------------------------
async function initTeam() {
  const section = document.querySelector('.slide.team');
  const canvas = document.getElementById('team3d');
  if (!section || !canvas) return;

  const names = ['captain', 'knight', 'undead', 'archer', 'sniper'];
  const DUR = [3.11, 2.99, 2.88, 2.76, 2.65]; // seconds of walking, mirrors --dur in the CSS
  const START = 0.3;
  const TURN = 0.55;
  const FEET_Y = -226;
  const SCALE = 176;

  const renderer = makeRenderer(canvas, true);
  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(20, 16 / 9, 100, 6000);
  camera.position.set(0, 0, 2042);

  scene.add(new THREE.HemisphereLight(0xffffff, 0x4a3a6a, 1.5));
  const key = new THREE.DirectionalLight(0xfff0dc, 2.4);
  key.position.set(-400, 700, 900);
  scene.add(key);
  const rim = new THREE.DirectionalLight(0x6fe3e8, 1.6);
  rim.position.set(200, 300, -700);
  scene.add(rim);

  const blob = new THREE.CanvasTexture((() => {
    const c = document.createElement('canvas');
    c.width = c.height = 64;
    const g = c.getContext('2d');
    const gr = g.createRadialGradient(32, 32, 2, 32, 32, 32);
    gr.addColorStop(0, 'rgba(0,0,0,.65)');
    gr.addColorStop(1, 'rgba(0,0,0,0)');
    g.fillStyle = gr;
    g.fillRect(0, 0, 64, 64);
    return c;
  })());

  const heroes = [];
  const glbs = await Promise.all(names.map((n) => load(`assets/models/${n}.glb`)));
  glbs.forEach((gltf, i) => {
    const root = gltf.scene;
    root.scale.setScalar(SCALE);
    root.traverse((o) => {
      if (o.isMesh) {
        o.frustumCulled = false;
        const mats = Array.isArray(o.material) ? o.material : [o.material];
        mats.forEach((m) => { m.roughness = 0.9; m.metalness = 0; });
      }
    });
    const holder = new THREE.Group();
    holder.add(root);
    const shadow = new THREE.Mesh(new THREE.PlaneGeometry(210, 90), new THREE.MeshBasicMaterial({ map: blob, transparent: true, depthWrite: false }));
    shadow.rotation.x = -Math.PI / 2;
    shadow.position.y = 2;
    holder.add(shadow);
    scene.add(holder);
    const mixer = new THREE.AnimationMixer(root);
    const clip = (n) => THREE.AnimationClip.findByName(gltf.animations, n);
    const walk = mixer.clipAction(clip('Walk'));
    const idle = mixer.clipAction(clip('Idle'));
    walk.timeScale = 2.04;
    walk.play();
    heroes.push({ holder, root, mixer, walk, idle, switched: false, tx: 156 + 242 * i - 640, from: -(1556 - 58 * i) });
  });

  const st = { k: 0 };
  let active = false;
  let t0 = 0;
  let last = 0;

  function frame(now) {
    if (!active) return;
    requestAnimationFrame(frame);
    const dt = Math.max(0, Math.min(0.05, (now - last) / 1000));
    last = now;
    fit(renderer, canvas, camera, st);
    const t = reduceMotion ? 99 : (now - t0) / 1000;
    heroes.forEach((h, i) => {
      const dur = DUR[i];
      const arr = START + dur;
      const p = Math.min(Math.max((t - START) / dur, 0), 1);
      h.holder.position.set(h.tx + h.from * (1 - p), FEET_Y, 0);
      h.holder.visible = t > START - 0.05;
      const turn = Math.min(Math.max((t - arr) / TURN, 0), 1);
      const ease = turn * turn * (3 - 2 * turn);
      h.root.rotation.y = (Math.PI / 2) * (1 - ease) * 0.92;
      if (t >= arr && !h.switched) {
        h.switched = true;
        h.walk.fadeOut(0.3);
        h.idle.reset().fadeIn(0.3).play();
      }
      h.mixer.update(dt);
    });
    renderer.render(scene, camera);
  }

  function restart() {
    t0 = performance.now();
    heroes.forEach((h) => {
      h.switched = false;
      h.idle.stop();
      h.walk.reset().play();
      h.walk.setEffectiveWeight(1);
    });
  }

  window.__probeTeam = () => probe(renderer, scene, camera, canvas);
  whenActive(section, (on) => {
    if (on && !active) {
      active = true;
      restart();
      last = performance.now();
      requestAnimationFrame(frame);
    } else if (!on) {
      active = false;
    }
  });
  section.classList.add('has3d');
}

// ---------------------------------------------------------------------------------------------
// Cover: the fox and the Bulwark as particles, frozen mid-clash
// ---------------------------------------------------------------------------------------------
const POSE = {
  fox: { clip: 'Slice', time: 0.55, x: -2.05, yaw: Math.PI / 2, span: 0.11 },
  bulwark: { clip: 'Slam', time: 0.7, x: 1.15, yaw: -Math.PI / 2 },
};

function rng(seed) {
  let s = seed >>> 0;
  return () => ((s = (s * 1664525 + 1013904223) >>> 0) / 4294967296);
}

// Surface points of a posed skinned model, shaded by facing, tinted by a palette
function sampleModel(gltf, pose, count, palette, rand) {
  const root = gltf.scene;
  root.position.x = pose.x;
  root.rotation.y = pose.yaw;
  const mixer = new THREE.AnimationMixer(root);
  const action = mixer.clipAction(THREE.AnimationClip.findByName(gltf.animations, pose.clip));
  action.play();
  mixer.setTime(pose.time);
  root.updateMatrixWorld(true);

  const tris = [];
  let totalArea = 0;
  const a = new THREE.Vector3(), b = new THREE.Vector3(), c = new THREE.Vector3();
  const ab = new THREE.Vector3(), ac = new THREE.Vector3(), n = new THREE.Vector3();
  root.traverse((o) => {
    if (!o.isMesh) return;
    const mname = (o.material && o.material.name) || '';
    if (/glow|ring|eyes/i.test(mname)) return;
    for (let p = o; p; p = p.parent) if (!p.visible) return;
    if (o.skeleton) o.skeleton.update();
    const geo = o.geometry;
    const index = geo.index;
    const triCount = (index ? index.count : geo.attributes.position.count) / 3;
    for (let t = 0; t < triCount; t++) {
      const i0 = index ? index.getX(t * 3) : t * 3;
      const i1 = index ? index.getX(t * 3 + 1) : t * 3 + 1;
      const i2 = index ? index.getX(t * 3 + 2) : t * 3 + 2;
      o.getVertexPosition(i0, a).applyMatrix4(o.matrixWorld);
      o.getVertexPosition(i1, b).applyMatrix4(o.matrixWorld);
      o.getVertexPosition(i2, c).applyMatrix4(o.matrixWorld);
      ab.subVectors(b, a);
      ac.subVectors(c, a);
      n.crossVectors(ab, ac);
      const area = n.length() * 0.5;
      if (area < 1e-9) continue;
      n.normalize();
      totalArea += area;
      tris.push({ a: a.clone(), b: b.clone(), c: c.clone(), n: n.clone(), area });
    }
  });

  // cumulative area table for sampling
  const cum = new Float32Array(tris.length);
  let acc = 0;
  tris.forEach((t, i) => { acc += t.area; cum[i] = acc; });

  const pos = new Float32Array(count * 3);
  const col = new Float32Array(count * 3);
  const L = new THREE.Vector3(-0.4, 0.8, 0.55).normalize();
  const tmp = new THREE.Color();
  for (let k = 0; k < count; k++) {
    const r = rand() * acc;
    let lo = 0, hi = cum.length - 1;
    while (lo < hi) {
      const mid = (lo + hi) >> 1;
      if (cum[mid] < r) lo = mid + 1; else hi = mid;
    }
    const t = tris[lo];
    let u = rand(), v = rand();
    if (u + v > 1) { u = 1 - u; v = 1 - v; }
    const w = 1 - u - v;
    const x = t.a.x * w + t.b.x * u + t.c.x * v;
    const y = t.a.y * w + t.b.y * u + t.c.y * v;
    const z = t.a.z * w + t.b.z * u + t.c.z * v;
    pos[k * 3] = x; pos[k * 3 + 1] = y; pos[k * 3 + 2] = z;
    const lit = 0.3 + 0.7 * Math.max(0, t.n.dot(L));
    const rimv = Math.pow(1 - Math.abs(t.n.z), 2.2);
    const pick = palette[Math.floor(rand() * palette.length)];
    tmp.set(pick);
    const gain = 0.35 + lit * 1.25 + rimv * 1.1;
    col[k * 3] = tmp.r * gain; col[k * 3 + 1] = tmp.g * gain; col[k * 3 + 2] = tmp.b * gain;
  }
  return { pos, col };
}

const VERT = `
  attribute float aSize; attribute float aPhase; attribute vec3 aMove; attribute float aRise;
  uniform float uTime; uniform float uPx;
  varying vec3 vCol; varying float vA;
  void main() {
    vec3 p = position + aMove * sin(uTime * (0.5 + aPhase) + aPhase * 40.0);
    float fade = 1.0;
    if (aRise > 0.0) {
      float f = fract(aPhase * 7.0 + uTime * aRise);
      p.y += f * 3.2;
      p.x += sin(uTime * 0.7 + aPhase * 30.0) * 0.15 * f;
      fade = sin(f * 3.14159);
    }
    vec4 mv = modelViewMatrix * vec4(p, 1.0);
    gl_Position = projectionMatrix * mv;
    gl_PointSize = max(1.0, aSize * uPx / -mv.z);
    vCol = color; vA = fade;
  }`;
const FRAG = `
  varying vec3 vCol; varying float vA;
  void main() {
    float d = length(gl_PointCoord - 0.5);
    float a = smoothstep(0.5, 0.0, d);
    a *= a;
    gl_FragColor = vec4(vCol * a * vA, a * vA);
  }`;

async function initCover() {
  const section = document.querySelector('.slide.cover');
  const canvas = document.getElementById('cover3d');
  if (!section || !canvas) return;

  const [foxGltf, bulGltf] = await Promise.all([load('assets/models/fox.glb'), load('assets/models/bulwark.glb')]);
  const rand = rng(20260);

  const parts = [];
  const add = (pos, col, size, move, rise) => {
    const n = pos.length / 3;
    const sizes = new Float32Array(n).fill(size);
    const phase = new Float32Array(n);
    const mv = new Float32Array(n * 3);
    const rs = new Float32Array(n).fill(rise || 0);
    for (let i = 0; i < n; i++) {
      phase[i] = rand();
      const m = move * (0.4 + rand());
      mv[i * 3] = (rand() - 0.5) * m; mv[i * 3 + 1] = (rand() - 0.5) * m; mv[i * 3 + 2] = (rand() - 0.5) * m;
      sizes[i] = size * (0.6 + rand() * 0.9);
    }
    parts.push({ pos, col, sizes, phase, mv, rs });
  };

  const FOX = ['#ff4a1c', '#ff7a3c', '#ff9a52', '#d2263a', '#ffc65c'];
  const NEC = ['#2f6bff', '#4f8dff', '#6fe3e8', '#6a4cff', '#9ad0ff'];

  const fox = sampleModel(foxGltf, POSE.fox, 80000, FOX, rand);
  add(fox.pos, fox.col, 0.016, 0.012);
  const bul = sampleModel(bulGltf, POSE.bulwark, 110000, NEC, rand);
  add(bul.pos, bul.col, 0.019, 0.012);

  // the floor itself is a real dark plane (below); on it, only a few faint specks like the closing slide
  {
    const n = 260;
    const pos = new Float32Array(n * 3), col = new Float32Array(n * 3);
    const c = new THREE.Color('#9aa3c8');
    for (let i = 0; i < n; i++) {
      pos[i * 3] = (rand() - 0.5) * 26 + 0.2; pos[i * 3 + 1] = 0.004; pos[i * 3 + 2] = (rand() - 0.5) * 18;
      const k = 0.18 + rand() * 0.28;
      col[i * 3] = c.r * k; col[i * 3 + 1] = c.g * k; col[i * 3 + 2] = c.b * k;
    }
    add(pos, col, 0.05, 0.0);
  }
  // rune circle under the duel
  {
    const n = 0;
    const pos = new Float32Array(n * 3), col = new Float32Array(n * 3);
    const c = new THREE.Color();
    for (let i = 0; i < n; i++) {
      const ring = rand() < 0.6 ? 2.7 : 3.15;
      const th = rand() * Math.PI * 2;
      pos[i * 3] = Math.cos(th) * ring + 0.15; pos[i * 3 + 1] = 0.01; pos[i * 3 + 2] = Math.sin(th) * ring;
      c.set(Math.cos(th) < 0 ? '#ff8a3c' : '#6fe3e8').multiplyScalar(0.5);
      col[i * 3] = c.r; col[i * 3 + 1] = c.g; col[i * 3 + 2] = c.b;
    }
    add(pos, col, 0.026, 0.0);
  }
  // starfield
  {
    const n = 250;
    const pos = new Float32Array(n * 3), col = new Float32Array(n * 3);
    const c = new THREE.Color();
    for (let i = 0; i < n; i++) {
      const r = 30 + rand() * 40, th = rand() * Math.PI * 2, ph = Math.acos(Math.min(1, rand() * 1.6 - 0.35));
      pos[i * 3] = Math.cos(th) * Math.sin(ph) * r; pos[i * 3 + 1] = Math.cos(ph) * r * 0.7; pos[i * 3 + 2] = Math.sin(th) * Math.sin(ph) * r;
      c.set(rand() < 0.7 ? '#cfd8ff' : '#ffd9b0').multiplyScalar(0.18 + rand() * 0.4);
      col[i * 3] = c.r; col[i * 3 + 1] = c.g; col[i * 3 + 2] = c.b;
    }
    add(pos, col, 0.16, 0.0);
  }
  // VFX: the fox's blade leaves a green smear from where it was to where it is now
  {
    const sword = foxGltf.scene.getObjectByName('FoxSword');
    const hand = foxGltf.scene.getObjectByName('hand_R');
    const mixer = new THREE.AnimationMixer(foxGltf.scene);
    mixer.clipAction(THREE.AnimationClip.findByName(foxGltf.animations, POSE.fox.clip)).play();
    mixer.setTime(POSE.fox.time);
    foxGltf.scene.updateMatrixWorld(true);
    // the blade tip is the sword vertex farthest from the hand
    const sp = sword.geometry.attributes.position, v = new THREE.Vector3();
    const handLocal = sword.worldToLocal(hand.getWorldPosition(new THREE.Vector3()));
    let far = -1, tipLocal = new THREE.Vector3();
    for (let i = 0; i < sp.count; i++) {
      v.fromBufferAttribute(sp, i);
      const d = v.distanceTo(handLocal);
      if (d > far) { far = d; tipLocal.copy(v); }
    }
    const STEPS = 56, SPAN = POSE.fox.span;
    const frames = [];
    for (let s = 0; s <= STEPS; s++) {
      mixer.setTime(POSE.fox.time - SPAN + (SPAN * s) / STEPS);
      foxGltf.scene.updateMatrixWorld(true);
      const tip = tipLocal.clone().applyMatrix4(sword.matrixWorld);
      const grip = hand.getWorldPosition(new THREE.Vector3());
      frames.push({ tip, base: grip.clone().lerp(tip, 0.3) });
    }
    const PER = 46;
    const n = (STEPS + 1) * PER + 900;
    const pos = new Float32Array(n * 3), col = new Float32Array(n * 3);
    const c = new THREE.Color(), hot = new THREE.Color('#e8ffd0'), mid = new THREE.Color('#3dff8a'), cold = new THREE.Color('#0fae7a');
    let o = 0;
    const put = (p, age, k) => { // age 0 = old, 1 = new
      pos[o * 3] = p.x; pos[o * 3 + 1] = p.y; pos[o * 3 + 2] = p.z;
      if (age > 0.85) c.copy(mid).lerp(hot, (age - 0.85) / 0.15); else c.copy(cold).lerp(mid, age / 0.85);
      c.multiplyScalar(k);
      col[o * 3] = c.r; col[o * 3 + 1] = c.g; col[o * 3 + 2] = c.b;
      o++;
    };
    for (let s = 0; s <= STEPS; s++) {
      const age = s / STEPS, f = frames[s];
      const strength = 0.15 + Math.pow(age, 1.6) * 1.35;
      for (let i = 0; i < PER; i++) {
        const u = Math.pow(rand(), 0.55); // more points toward the tip
        const p = f.base.clone().lerp(f.tip, u);
        p.x += (rand() - 0.5) * 0.04; p.y += (rand() - 0.5) * 0.04; p.z += (rand() - 0.5) * 0.04;
        put(p, age, strength * (0.5 + 0.9 * u));
      }
    }
    // sparks shaken off the blade where it passed, and a bright head at its newest position
    for (let i = 0; i < 700; i++) {
      const age = rand(), f = frames[Math.floor(age * STEPS)];
      const p = f.tip.clone().lerp(f.base, rand() * 0.5);
      p.x += (rand() - 0.5) * 0.5; p.y += (rand() - 0.5) * 0.4; p.z += (rand() - 0.5) * 0.5;
      put(p, age, 0.6 + rand() * 0.9);
    }
    const head = frames[STEPS];
    for (let i = 0; i < 200; i++) {
      const p = head.tip.clone().lerp(head.base, rand() * 0.35);
      p.x += (rand() - 0.5) * 0.12; p.y += (rand() - 0.5) * 0.12; p.z += (rand() - 0.5) * 0.12;
      put(p, 1, 1.6);
    }
    add(pos.subarray(0, o * 3), col.subarray(0, o * 3), 0.032, 0.012);
  }
  // embers rising off both sides
  {
    const n = 90;
    const pos = new Float32Array(n * 3), col = new Float32Array(n * 3);
    const c = new THREE.Color();
    for (let i = 0; i < n; i++) {
      const x = (rand() - 0.5) * 7 + 0.2;
      pos[i * 3] = x; pos[i * 3 + 1] = 0.05; pos[i * 3 + 2] = (rand() - 0.5) * 4;
      c.set(x < 0.2 ? '#ff7a3c' : '#6fb4ff').multiplyScalar(1.1);
      col[i * 3] = c.r; col[i * 3 + 1] = c.g; col[i * 3 + 2] = c.b;
    }
    add(pos, col, 0.05, 0.0, 0.05);
    parts[parts.length - 1].rs.fill(0.05);
  }

  const total = parts.reduce((s, p) => s + p.pos.length / 3, 0);
  const pos = new Float32Array(total * 3), col = new Float32Array(total * 3);
  const sizes = new Float32Array(total), phase = new Float32Array(total), mv = new Float32Array(total * 3), rs = new Float32Array(total);
  let o = 0;
  parts.forEach((p) => {
    const n = p.pos.length / 3;
    pos.set(p.pos, o * 3); col.set(p.col, o * 3); sizes.set(p.sizes, o); phase.set(p.phase, o); mv.set(p.mv, o * 3); rs.set(p.rs, o);
    o += n;
  });
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  geo.setAttribute('color', new THREE.BufferAttribute(col, 3));
  geo.setAttribute('aSize', new THREE.BufferAttribute(sizes, 1));
  geo.setAttribute('aPhase', new THREE.BufferAttribute(phase, 1));
  geo.setAttribute('aMove', new THREE.BufferAttribute(mv, 3));
  geo.setAttribute('aRise', new THREE.BufferAttribute(rs, 1));
  const uniforms = { uTime: { value: 0 }, uPx: { value: 800 } };
  const mat = new THREE.ShaderMaterial({
    uniforms, vertexShader: VERT, fragmentShader: FRAG, vertexColors: true,
    transparent: true, depthWrite: false, blending: THREE.AdditiveBlending,
  });
  const points = new THREE.Points(geo, mat);
  points.frustumCulled = false;

  const renderer = makeRenderer(canvas, false);
  renderer.setClearColor(0x07040e, 1);
  const scene = new THREE.Scene();
  scene.fog = new THREE.Fog(0x07040e, 16, 62);
  // dark mottled floor, the same navy ground as the closing slide
  {
    const cv = document.createElement('canvas');
    cv.width = cv.height = 256;
    const g = cv.getContext('2d');
    g.fillStyle = '#0b0b17';
    g.fillRect(0, 0, 256, 256);
    for (let i = 0; i < 520; i++) {
      const x = rand() * 256, y = rand() * 256, r = 6 + rand() * 26;
      const light = rand() < 0.5;
      const gr = g.createRadialGradient(x, y, 0, x, y, r);
      gr.addColorStop(0, light ? 'rgba(40,44,72,0.10)' : 'rgba(0,0,6,0.16)');
      gr.addColorStop(1, 'rgba(0,0,0,0)');
      g.fillStyle = gr;
      g.fillRect(x - r, y - r, r * 2, r * 2);
    }
    const tex = new THREE.CanvasTexture(cv);
    tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
    tex.repeat.set(16, 16);
    tex.colorSpace = THREE.SRGBColorSpace;
    const floor = new THREE.Mesh(new THREE.PlaneGeometry(160, 160), new THREE.MeshBasicMaterial({ map: tex }));
    floor.rotation.x = -Math.PI / 2;
    floor.position.y = -0.02;
    floor.renderOrder = -1;
    scene.add(floor);
  }
  scene.add(points);
  const camera = new THREE.PerspectiveCamera(32, 16 / 9, 0.1, 200);

  // --- camera: drifts between good angles; hold and drag to look around, let go and it eases back
  const FOCUS = new THREE.Vector3(-0.1, 1.5, 0);
  const SHOTS = [
    { yaw: 16, pitch: 6, dist: 9.2 },
    { yaw: -30, pitch: 2, dist: 7.2 },
    { yaw: 58, pitch: 10, dist: 8.8 },
    { yaw: 4, pitch: 20, dist: 9.9 },
    { yaw: -58, pitch: 7, dist: 8.5 },
  ];
  const HOLD = 5.5;
  const cam = { yaw: SHOTS[0].yaw, pitch: SHOTS[0].pitch, dist: SHOTS[0].dist };
  const user = { yaw: 0, pitch: 0, dragging: false, lastInput: 0 };

  function auto(t) {
    const f = t / HOLD;
    const i = Math.floor(f) % SHOTS.length;
    const j = (i + 1) % SHOTS.length;
    let u = f - Math.floor(f);
    u = THREE.MathUtils.smoothstep(u, 0.45, 1.0);
    const A = SHOTS[i], B = SHOTS[j];
    return { yaw: A.yaw + (B.yaw - A.yaw) * u, pitch: A.pitch + (B.pitch - A.pitch) * u, dist: A.dist + (B.dist - A.dist) * u };
  }

  let px = 0, py = 0;
  const stop = (e) => e.stopPropagation();
  ['click', 'touchstart', 'touchend', 'dblclick'].forEach((ev) => canvas.addEventListener(ev, stop));
  canvas.addEventListener('pointerdown', (e) => {
    e.stopPropagation();
    user.dragging = true; px = e.clientX; py = e.clientY;
    canvas.setPointerCapture(e.pointerId);
    section.classList.add('is-dragging');
  });
  canvas.addEventListener('pointermove', (e) => {
    if (!user.dragging) return;
    const s = stageScale(canvas);
    user.yaw -= (e.clientX - px) / s * 0.28;
    user.pitch += (e.clientY - py) / s * 0.2;
    px = e.clientX; py = e.clientY;
    user.lastInput = performance.now();
  });
  const release = () => { user.dragging = false; user.lastInput = performance.now(); section.classList.remove('is-dragging'); };
  canvas.addEventListener('pointerup', release);
  canvas.addEventListener('pointercancel', release);

  const st = { k: 0, onFit: null };
  const view = () => {
    const w = canvas.clientWidth, h = canvas.clientHeight;
    camera.setViewOffset(w, h, -w * 0.17, 0, w, h); // pushes the duel to the right, out from under the title
    uniforms.uPx.value = (h * st.k) / (2 * Math.tan(THREE.MathUtils.degToRad(camera.fov / 2)));
  };
  st.onFit = view;

  let active = false;
  let last = 0;
  let clock = 0;
  const target = new THREE.Vector3();

  function frame(now) {
    if (!active) return;
    requestAnimationFrame(frame);
    const dt = Math.max(0, Math.min(0.05, (now - last) / 1000));
    last = now;
    clock += dt;
    fit(renderer, canvas, camera, st);
    if (!st.k) return;
    uniforms.uTime.value = clock;

    if (!user.dragging && now - user.lastInput > 1400) {
      const k = 1 - Math.exp(-dt * 1.6);
      user.yaw -= user.yaw * k;
      user.pitch -= user.pitch * k;
    }
    const want = auto(reduceMotion ? 0 : clock);
    const k = 1 - Math.exp(-dt * 3.2);
    cam.yaw += (want.yaw + user.yaw - cam.yaw) * k;
    cam.pitch += (THREE.MathUtils.clamp(want.pitch + user.pitch, -4, 70) - cam.pitch) * k;
    cam.dist += (want.dist - cam.dist) * k;
    const yaw = THREE.MathUtils.degToRad(cam.yaw), pitch = THREE.MathUtils.degToRad(cam.pitch);
    target.copy(FOCUS);
    camera.position.set(
      FOCUS.x + Math.sin(yaw) * Math.cos(pitch) * cam.dist,
      Math.max(0.15, FOCUS.y + Math.sin(pitch) * cam.dist),
      FOCUS.z + Math.cos(yaw) * Math.cos(pitch) * cam.dist
    );
    camera.lookAt(target);
    renderer.render(scene, camera);
  }

  window.__probeCover = () => probe(renderer, scene, camera, canvas);
  window.__coverInfo = () => ({
    cam: { ...cam },
    boxes: [0, 1].map((k) => {
      const p = parts[k].pos, mn = [1e9, 1e9, 1e9], mx = [-1e9, -1e9, -1e9];
      for (let i = 0; i < p.length; i++) { mn[i % 3] = Math.min(mn[i % 3], p[i]); mx[i % 3] = Math.max(mx[i % 3], p[i]); }
      return { min: mn.map((v) => +v.toFixed(2)), max: mx.map((v) => +v.toFixed(2)) };
    }),
  });
  whenActive(section, (on) => {
    if (on && !active) {
      active = true;
      last = performance.now();
      requestAnimationFrame(frame);
    } else if (!on) {
      active = false;
    }
  });

  // the 3D scene replaces the looping video
  const vid = section.querySelector('video.art');
  if (vid) { vid.classList.remove('bgloop'); vid.pause(); }
  section.classList.add('has3d');
}

initTeam().catch((e) => console.warn('team 3D unavailable', e));
initCover().catch((e) => console.warn('cover 3D unavailable', e));

window.Deck3D = { load, probe, whenActive, makeRenderer, fit };
})();
