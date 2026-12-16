// Slide "Giảm tải đồ họa": a corner of the arena built from the game's own decoration, where every
// draw call can be painted its own colour. The counter is read from the renderer, shadow pass included.
// Without WebGL the slide keeps its dot charts.
(function () {
"use strict";
const THREE = window.THREE;
const { load, whenActive, fit, makeRenderer, probe } = window.Deck3D;

const section = document.querySelector('.slide.draw');
const lab = document.getElementById('drawLab');
const canvas = document.getElementById('draw3d');

// how many of each, how tall (m), and whether it counts as a small object for the shadow switch
const KINDS = [
  { name: 'tree_0', n: 7, size: 4.6, ring: [6.2, 9.4], small: false },
  { name: 'tree_1', n: 7, size: 3.2, ring: [5.4, 9.2], small: false },
  { name: 'tree_2', n: 6, size: 4.2, ring: [6.6, 9.6], small: false },
  { name: 'bush_a', n: 14, size: 0.95, ring: [3.2, 8.6], small: false },
  { name: 'bush_b', n: 14, size: 0.7, ring: [2.4, 8.2], small: false },
  { name: 'grass_a', n: 85, size: 0.55, ring: [0.3, 9.0], small: true },
  { name: 'grass_b', n: 75, size: 0.5, ring: [0.3, 9.0], small: true },
  { name: 'pebble_a', n: 32, size: 0.22, ring: [0.3, 8.6], small: true },
  { name: 'pebble_b', n: 28, size: 0.26, ring: [0.3, 8.6], small: true },
  { name: 'rock_a', n: 11, size: 0.75, ring: [1.6, 7.6], small: true },
  { name: 'rock_b', n: 10, size: 0.6, ring: [1.4, 7.4], small: true },
  { name: 'skull', n: 12, size: 0.42, ring: [0.3, 6.0], small: true },
  { name: 'bones', n: 20, size: 0.16, ring: [0.3, 6.4], small: true },
];

let seed = 7713;
const rand = () => {
  seed = (seed + 0x6d2b79f5) | 0;
  let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
};

let colourIndex = 0;
const nextColour = () => new THREE.Color().setHSL((colourIndex++ * 0.618034) % 1, 0.85, 0.56);

// flat colour for the "one colour per draw call" view; the texture only keeps its cut-out shape
function paintOf(source, colour) {
  const m = new THREE.MeshLambertMaterial({ color: colour, map: source.map, alphaTest: source.alphaTest, side: source.side, emissive: colour, emissiveIntensity: 0.28 });
  m.onBeforeCompile = (shader) => {
    shader.fragmentShader = shader.fragmentShader.replace('#include <map_fragment>', '#ifdef USE_MAP\n diffuseColor.a *= texture2D( map, vMapUv ).a;\n#endif');
  };
  m.customProgramCacheKey = () => 'draw-paint';
  return m;
}

async function init() {
  if (!section || !lab || !canvas) return;
  const gltf = await load('assets/models/scenery.glb');
  gltf.scene.updateMatrixWorld(true);

  const renderer = makeRenderer(canvas, true);
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFShadowMap;
  renderer.info.autoReset = false; // so the shadow pass is counted too

  const scene = new THREE.Scene();
  scene.fog = new THREE.Fog(0x0e0a17, 22, 42);
  scene.add(new THREE.HemisphereLight(0xffffff, 0x3b3158, 1.7));
  const sun = new THREE.DirectionalLight(0xffedd0, 2.7);
  sun.position.set(-9, 15, 7);
  sun.castShadow = true;
  sun.shadow.mapSize.set(2048, 2048);
  Object.assign(sun.shadow.camera, { left: -13, right: 13, top: 13, bottom: -13, near: 2, far: 42 });
  sun.shadow.camera.updateProjectionMatrix();
  sun.shadow.bias = -0.0004;
  scene.add(sun);
  const ground = new THREE.Mesh(new THREE.CircleGeometry(10.4, 72), new THREE.MeshStandardMaterial({ color: 0x55663b, roughness: 1 }));
  ground.rotation.x = -Math.PI / 2;
  ground.receiveShadow = true;
  scene.add(ground);

  const loose = new THREE.Group();   // one mesh per object: one draw call each
  const batched = new THREE.Group(); // one InstancedMesh per model: one draw call per model
  scene.add(loose, batched);
  const meshes = []; // { mesh, real, paint, small }

  const register = (mesh, source, small, parent) => {
    mesh.frustumCulled = false;
    mesh.receiveShadow = !small;
    parent.add(mesh);
    meshes.push({ mesh, real: source, paint: paintOf(source, nextColour()), small });
  };

  for (const kind of KINDS) {
    const node = gltf.scene.getObjectByName(kind.name);
    if (!node) throw new Error('scenery.glb has no ' + kind.name);
    const parts = [];
    node.traverse((o) => { if (o.isMesh) parts.push(o); });
    const box = new THREE.Box3().setFromObject(node);
    const dim = box.getSize(new THREE.Vector3());
    const k = kind.size / dim.y;
    const centre = box.getCenter(new THREE.Vector3());
    const normalise = new THREE.Matrix4().makeScale(k, k, k)
      .multiply(new THREE.Matrix4().makeTranslation(-centre.x, -box.min.y, -centre.z));

    const places = [];
    for (let i = 0; i < kind.n; i++) {
      const a = rand() * Math.PI * 2;
      const r = Math.sqrt(kind.ring[0] ** 2 + rand() * (kind.ring[1] ** 2 - kind.ring[0] ** 2));
      const s = 0.8 + rand() * 0.45;
      places.push(new THREE.Matrix4().compose(
        new THREE.Vector3(Math.cos(a) * r, 0, Math.sin(a) * r),
        new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 1, 0), rand() * Math.PI * 2),
        new THREE.Vector3(s, s, s)
      ).multiply(normalise));
    }

    for (const part of parts) {
      const source = part.material;
      source.metalness = 0;
      const local = part.matrixWorld;
      for (const place of places) {
        const mesh = new THREE.Mesh(part.geometry, source);
        mesh.matrixAutoUpdate = false;
        mesh.matrix.multiplyMatrices(place, local);
        register(mesh, source, kind.small, loose);
      }
      const inst = new THREE.InstancedMesh(part.geometry, source, places.length);
      places.forEach((place, i) => inst.setMatrixAt(i, new THREE.Matrix4().multiplyMatrices(place, local)));
      inst.instanceMatrix.needsUpdate = true;
      register(inst, source, kind.small, batched);
    }
  }

  const camera = new THREE.PerspectiveCamera(33, 16 / 10, 0.1, 100);
  const counter = lab.querySelector('#drawCount');
  const buttons = {};
  lab.querySelectorAll('[data-draw]').forEach((b) => { buttons[b.dataset.draw] = b; });
  const opt = { paint: false, noShadow: false, batch: false };
  let slow = null; // { shown, list } while the frame is being drawn call by call

  const apply = () => {
    loose.visible = !opt.batch;
    batched.visible = opt.batch;
    meshes.forEach((e) => {
      e.mesh.material = opt.paint ? e.paint : e.real;
      e.mesh.castShadow = !(opt.noShadow && e.small);
      e.mesh.visible = true;
    });
    for (const key in opt) buttons[key].classList.toggle('on', opt[key]);
    slow = null;
    buttons.slow.classList.remove('on');
  };

  // the slide's steps drive the switches: look at the calls, drop small shadows, then batch
  const fromSteps = () => {
    const n = section._step || 0;
    opt.paint = n >= 1;
    opt.noShadow = n >= 2;
    opt.batch = n >= 3;
    apply();
  };
  ['paint', 'noShadow', 'batch'].forEach((key) => buttons[key].addEventListener('click', () => { opt[key] = !opt[key]; apply(); }));
  buttons.slow.addEventListener('click', () => {
    opt.paint = true;
    apply();
    const list = meshes.filter((e) => e.mesh.parent === (opt.batch ? batched : loose));
    list.forEach((e) => { e.mesh.visible = false; });
    slow = { shown: 0, list };
    buttons.slow.classList.add('on');
  });
  fromSteps();

  ['click', 'pointerdown', 'touchstart', 'touchend', 'keydown'].forEach((ev) => lab.addEventListener(ev, (e) => e.stopPropagation()));
  lab.addEventListener('pointerup', () => { if (document.activeElement && lab.contains(document.activeElement)) document.activeElement.blur(); });

  // three presses of the clicker, registered only once the stage really works
  const marks = document.createElement('div');
  marks.hidden = true;
  marks.innerHTML = [1, 2, 3].map((n) => `<i data-step="${n}"></i>`).join('');
  section.appendChild(marks);
  section.classList.add('has3d');
  document.dispatchEvent(new CustomEvent('deck:steps', { detail: section }));
  let seen = section._step || 0;
  new MutationObserver(() => {
    if ((section._step || 0) !== seen) { seen = section._step || 0; fromSteps(); }
  }).observe(marks, { attributes: true, subtree: true, attributeFilter: ['class'] });

  let calls = 0, shownCalls = 0, angle = 0.6;
  const render = () => {
    renderer.info.reset();
    renderer.render(scene, camera);
    calls = renderer.info.render.calls;
  };
  const tick = (dt) => {
    angle += dt * 0.07;
    camera.position.set(Math.sin(angle) * 17.5, 10.2, Math.cos(angle) * 17.5);
    camera.lookAt(0, 0.6, 0);
    if (slow) {
      const before = Math.floor(slow.shown);
      slow.shown = Math.min(slow.list.length, slow.shown + dt * (opt.batch ? 5 : 55));
      for (let i = before; i < Math.floor(slow.shown); i++) slow.list[i].mesh.visible = true;
      if (slow.shown >= slow.list.length) { slow = null; buttons.slow.classList.remove('on'); }
    }
    render();
    shownCalls += (calls - shownCalls) * Math.min(1, 9 * dt);
    counter.textContent = String(Math.round(Math.abs(calls - shownCalls) < 1 ? calls : shownCalls));
  };

  const state = { k: 0 };
  let active = false, last = 0;
  const frame = (now) => {
    if (!active) return;
    const dt = Math.max(0, Math.min(0.05, (now - last) / 1000));
    last = now;
    fit(renderer, canvas, camera, state);
    tick(dt);
    requestAnimationFrame(frame);
  };
  whenActive(section, (on) => {
    if (on && !active) {
      active = true;
      state.k = 0;
      last = performance.now();
      fromSteps();
      requestAnimationFrame(frame);
    } else if (!on) {
      active = false;
    }
  });

  // debug hooks for checking the stage without looking at it
  window.__drawLab = {
    opt, apply,
    measure() { render(); return calls; },
    tick,
    get slow() { return slow && { shown: Math.floor(slow.shown), of: slow.list.length }; },
    probe: () => probe(renderer, scene, camera, canvas),
  };
}

init().catch((e) => console.warn('draw 3D unavailable', e));
})();
