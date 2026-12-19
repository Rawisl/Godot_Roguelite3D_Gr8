// Slide "Ba bài toán gameplay": one 3D stage, three acts (fast-forward, balance from Excel, stuck enemy),
// built from the game's own models. The act follows the slide's steps. Without WebGL the old cards stay.
(function () {
"use strict";
const THREE = window.THREE;
const { load, whenActive, fit, makeRenderer, probe } = window.Deck3D;

const section = document.querySelector('.slide.fix3');
const lab = document.getElementById('fixLab');
const canvas = document.getElementById('fix3d');
const $ = (sel) => lab.querySelector(sel);
const Y = new THREE.Vector3(0, 1, 0);

function prep(root, height) {
  root.traverse((o) => {
    if (!o.isMesh) return;
    o.frustumCulled = false;
    (Array.isArray(o.material) ? o.material : [o.material]).forEach((m) => { m.roughness = 0.9; m.metalness = 0; });
  });
  root.updateMatrixWorld(true);
  const box = new THREE.Box3().setFromObject(root);
  const k = height / (box.max.y - box.min.y);
  const inner = new THREE.Group();
  inner.add(root);
  inner.scale.setScalar(k);
  inner.position.y = -box.min.y * k;
  const holder = new THREE.Group();
  holder.add(inner);
  return holder;
}

const clipOf = (gltf, name) => THREE.AnimationClip.findByName(gltf.animations, name);

function makeWalker(gltf, height) {
  const holder = prep(gltf.scene, height);
  const mixer = new THREE.AnimationMixer(gltf.scene);
  mixer.clipAction(clipOf(gltf, 'Walk')).play();
  return { holder, mixer };
}

function makeRider(gltf) {
  const holder = prep(gltf.scene, 2.3);
  const root = gltf.scene;
  const mixer = new THREE.AnimationMixer(root);
  mixer.clipAction(clipOf(gltf, 'Sit')).play();
  const run = mixer.clipAction(clipOf(gltf, 'Run'));
  const walk = mixer.clipAction(clipOf(gltf, 'Walk'));
  run.play(); walk.play();
  const body = root.getObjectByName('body');
  const seat = root.getObjectByName('Rider');
  const seatY = seat ? seat.position.y : 0;
  const v = new THREE.Vector3();
  let bodyRest = null;
  return {
    holder,
    // speed in m/s picks the gait and its pace, like rider_model.gd
    update(dt, speed) {
      const running = speed > 3.6;
      run.setEffectiveWeight(running ? 1 : 0);
      walk.setEffectiveWeight(running ? 0 : 1);
      run.timeScale = Math.min(2.5, Math.max(0.4, speed / 5.5));
      walk.timeScale = speed < 0.2 ? 0 : Math.min(2.5, Math.max(0.4, speed / 2.5));
      mixer.update(dt);
      if (body && seat) {
        root.updateMatrixWorld(true);
        const y = root.worldToLocal(body.getWorldPosition(v)).y;
        if (bodyRest === null) bodyRest = y;
        seat.position.y = seatY + (y - bodyRest);
      }
    },
  };
}

function disc(radius, color, opacity) {
  const m = new THREE.Mesh(new THREE.CircleGeometry(radius, 48), new THREE.MeshBasicMaterial({ color, transparent: true, opacity, depthWrite: false }));
  m.rotation.x = -Math.PI / 2;
  m.position.y = 0.01;
  return m;
}

// ---------------------------------------------------------------- act 1: everything speeds up together
function buildSpeed(group, tower, walkers, clock) {
  let scale = 1, touched = false, autoClock = 0, gameTime = 0, cooldown = 0.6;
  tower.holder.position.set(-5.4, 0, 0);
  group.add(tower.holder, Object.assign(disc(1.5, 0xffc65c, 0.12), {}));
  group.children[group.children.length - 1].position.set(-5.4, 0.01, 0);

  const yawBone = tower.holder.getObjectByName('Ballista_1');
  const rest = yawBone ? yawBone.quaternion.clone() : null;
  const qp = new THREE.Quaternion(), qy = new THREE.Quaternion();
  let yaw = Math.PI / 2;

  const lanes = [-2.6, -0.9, 0.9, 2.6];
  const units = walkers.map((w, i) => {
    w.holder.rotation.y = -Math.PI / 2;
    group.add(w.holder);
    return { ...w, x: 1.5 + i * 1.7, z: lanes[i], hp: 3, dying: 0 };
  });
  const arrowGeo = new THREE.CylinderGeometry(0.05, 0.05, 1.1, 6).rotateX(Math.PI / 2);
  const arrowMat = new THREE.MeshBasicMaterial({ color: 0xffc65c });
  const arrows = [];
  const buttons = [...lab.querySelectorAll('[data-speed]')];
  const set = (n) => {
    scale = n;
    buttons.forEach((b) => b.classList.toggle('on', Number(b.dataset.speed) === n));
  };
  buttons.forEach((b) => b.addEventListener('click', () => { touched = true; set(Number(b.dataset.speed)); }));
  set(1);

  return {
    enter() { touched = false; autoClock = 0; set(1); },
    get scale() { return scale; },
    update(real) {
      if (!touched) {
        autoClock += real;
        const n = 1 + Math.floor(autoClock / 4.5) % 3;
        if (n !== scale) set(n);
      }
      const dt = real * scale; // the one clock every timer below reads
      gameTime += dt;
      clock.textContent = gameTime.toFixed(1).replace('.', ',') + ' s';
      let near = null;
      units.forEach((u) => {
        u.mixer.update(dt);
        if (u.dying > 0) {
          u.dying += dt;
          u.holder.scale.setScalar(Math.max(0.001, 1 - u.dying / 0.5));
          if (u.dying > 0.5) { u.dying = 0; u.hp = 3; u.x = 8.2; u.holder.scale.setScalar(1); }
        } else {
          u.x -= 1.15 * dt;
          if (u.x < -3.6) u.x = 8.2;
          if (!near || u.x < near.x) near = u;
        }
        u.holder.position.set(u.x, 0, u.z);
      });
      if (near) {
        const want = Math.atan2(near.x + 5.4, near.z);
        yaw += (want - yaw) * Math.min(1, 7 * dt);
      }
      if (yawBone) {
        yawBone.parent.getWorldQuaternion(qp);
        qy.setFromAxisAngle(Y, yaw);
        yawBone.quaternion.copy(qp).invert().multiply(qy).multiply(qp).multiply(rest);
      }
      cooldown -= dt;
      lab.style.setProperty('--cd', String(1 - Math.max(0, cooldown) / 1.2));
      if (cooldown <= 0 && near && near.x < 7.2) {
        cooldown = 1.2;
        const mesh = new THREE.Mesh(arrowGeo, arrowMat);
        mesh.position.set(-5.4, 2.7, 0);
        group.add(mesh);
        arrows.push({ mesh, target: near });
      }
      for (let i = arrows.length - 1; i >= 0; i--) {
        const a = arrows[i];
        const to = new THREE.Vector3(a.target.x, 0.9, a.target.z);
        const gap = to.clone().sub(a.mesh.position);
        const d = gap.length();
        const stepLen = 13 * dt;
        if (d <= stepLen || d < 0.15) {
          if (!a.target.dying && --a.target.hp <= 0) a.target.dying = 0.001;
          group.remove(a.mesh);
          arrows.splice(i, 1);
        } else {
          a.mesh.lookAt(to);
          a.mesh.position.addScaledVector(gap, stepLen / d);
        }
      }
    },
  };
}

// ---------------------------------------------------------------- act 2: edit the sheet, export, the rider changes
function buildBalance(group, rider) {
  let live = 6, pending = 6, touched = false, autoClock = 0, angle = 0, speedNow = 6, busy = 0;
  group.add(rider.holder);
  const R = 3.3, CX = 2.6;
  const ring = new THREE.Mesh(new THREE.RingGeometry(R - 0.04, R + 0.04, 96), new THREE.MeshBasicMaterial({ color: 0x6fe3e8, transparent: true, opacity: 0.35, side: THREE.DoubleSide, depthWrite: false }));
  ring.rotation.x = -Math.PI / 2;
  ring.position.set(CX, 0.015, 0);
  group.add(ring);
  const sheet = $('.sheet'), range = $('#fixSpeed'), cell = $('#fixCell'), term = $('#fixTerm'), btn = $('#fixExport');
  const show = () => {
    cell.textContent = String(pending);
    range.value = String(pending);
    sheet.classList.toggle('dirty', pending !== live);
  };
  const exportNow = () => {
    if (busy > 0) return;
    busy = 0.9;
    term.textContent = '> python tools/balance/generate.py';
    sheet.classList.add('running');
  };
  range.addEventListener('input', () => { touched = true; pending = Number(range.value); show(); term.textContent = 'Chưa xuất: game vẫn chạy số cũ'; });
  btn.addEventListener('click', () => { touched = true; exportNow(); });
  show();

  return {
    enter() { touched = false; autoClock = 0; },
    update(dt) {
      if (!touched) {
        const before = autoClock;
        autoClock = (autoClock + dt) % 12;
        const crossed = (t) => before < t && autoClock >= t;
        if (crossed(2.5)) { pending = 11; show(); term.textContent = 'Chưa xuất: game vẫn chạy số cũ'; }
        if (crossed(4.5)) exportNow();
        if (crossed(8.5)) { pending = 3; show(); term.textContent = 'Chưa xuất: game vẫn chạy số cũ'; }
        if (crossed(10.3)) exportNow();
      }
      if (busy > 0) {
        busy -= dt;
        if (busy <= 0) {
          busy = 0;
          live = pending;
          show();
          sheet.classList.remove('running');
          term.textContent = '✓ Đã sinh lại dữ liệu: move_speed = ' + live;
        }
      }
      speedNow += (live - speedNow) * Math.min(1, 4 * dt);
      angle += (speedNow / R) * dt;
      rider.holder.position.set(CX + Math.cos(angle) * R, 0, -Math.sin(angle) * R);
      rider.holder.rotation.y = angle + Math.PI;
      rider.update(dt, speedNow);
    },
  };
}

// ---------------------------------------------------------------- act 3: the stuck ladder from enemy.gd
function buildStuck(group, rider) {
  group.add(rider.holder);
  const rockMat = new THREE.MeshStandardMaterial({ color: 0x6d6480, roughness: 1, flatShading: true });
  [[1.3, -2.5, 1.25], [1.5, -0.9, 1.45], [1.2, 0.8, 1.35], [1.45, 2.4, 1.2], [2.0, -3.7, 0.9], [2.0, 3.6, 0.95]].forEach(([x, z, s], i) => {
    const rock = new THREE.Mesh(new THREE.DodecahedronGeometry(s, 0), rockMat);
    rock.position.set(x, s * 0.55, z);
    rock.rotation.set(i, i * 1.7, i * 0.6);
    group.add(rock);
  });
  const goal = disc(1.1, 0xffc65c, 0.28);
  goal.position.set(6.4, 0.01, 0);
  group.add(goal);
  const spawn = disc(1.1, 0xd2263a, 0.25);
  spawn.position.set(-6.2, 0.01, 0);
  group.add(spawn);

  const lineMat = new THREE.LineDashedMaterial({ color: 0x6fe3e8, dashSize: 0.35, gapSize: 0.22, transparent: true });
  const line = new THREE.Line(new THREE.BufferGeometry(), lineMat);
  group.add(line);
  const path = (pts) => {
    line.geometry.dispose();
    line.geometry = new THREE.BufferGeometry().setFromPoints(pts.map(([x, z]) => new THREE.Vector3(x, 0.06, z)));
    line.computeLineDistances();
  };

  const puffMat = new THREE.MeshBasicMaterial({ color: 0xcbbfa6, transparent: true, depthWrite: false });
  const puffs = [];
  for (let i = 0; i < 16; i++) {
    const p = new THREE.Mesh(new THREE.IcosahedronGeometry(0.28, 0), puffMat);
    p.visible = false;
    group.add(p);
    puffs.push(p);
  }

  const chips = [...lab.querySelectorAll('.ladder li')];
  const timer = $('#fixTimer');
  const WALL = -0.95; // where the rocks stop the horse
  const DETECT = 3, ESCALATE = 3, SINK = 1.4, REST = 1.8;
  let phase, t, x, z, window_, repathed;
  const chip = (n) => chips.forEach((c, i) => c.classList.toggle('on', i === n));
  const reset = () => {
    phase = 'run'; t = 0; x = -6.2; z = 0; window_ = 0; repathed = false;
    rider.holder.visible = true;
    puffs.forEach((p) => { p.visible = false; });
    path([[-6.2, 0], [6.4, 0]]);
    lineMat.color.set(0x6fe3e8);
    chip(-1);
    timer.textContent = 'Đang tiến tới thành';
  };
  $('#fixReplay').addEventListener('click', reset);
  reset();

  return {
    enter: reset,
    update(dt) {
      t += dt;
      let speed = 0;
      if (phase === 'run') {
        speed = 5;
        x += speed * dt;
        if (x >= WALL) { x = WALL; phase = 'blocked'; window_ = 0; t = 0; lineMat.color.set(0xd2263a); chip(0); }
      } else if (phase === 'blocked') {
        window_ += dt;
        speed = 1.6; // legs keep going, the body does not
        x = WALL + Math.sin(t * 6) * 0.12;
        z = repathed ? Math.sin(t * 1.3) * 0.9 : Math.sin(t * 2.1) * 0.25;
        const limit = repathed ? ESCALATE : DETECT;
        timer.textContent = 'Không tiến được: ' + Math.min(limit, window_).toFixed(1).replace('.', ',') + ' / ' + limit + ',0 s';
        if (window_ >= limit) {
          if (!repathed) {
            repathed = true; window_ = 0; chip(1);
            path([[x, z], [-0.6, 1.7], [0.1, 2.3], [6.4, 0]]);
          } else {
            phase = 'sink'; t = 0; chip(2);
            timer.textContent = 'Gỡ khỏi trận, wave vẫn kết thúc được';
            puffs.forEach((p, i) => {
              p.visible = true;
              p.userData.a = (i / puffs.length) * Math.PI * 2;
              p.userData.r = 0.9 + Math.random() * 1.1;
            });
          }
        }
      } else {
        const k = Math.min(1, t / SINK);
        puffMat.opacity = Math.max(0, 0.9 * (1 - t / (SINK + 0.5)));
        puffs.forEach((p) => {
          const r = p.userData.r * (0.5 + Math.sqrt(k));
          p.position.set(WALL + Math.cos(p.userData.a) * r, 0.2 + k * 1.1, z + Math.sin(p.userData.a) * r);
          p.scale.setScalar(0.7 + k * 1.6);
        });
        rider.holder.position.y = -2.6 * k * k;
        if (t > SINK + REST) reset();
      }
      if (phase !== 'sink') rider.holder.position.y = 0;
      rider.holder.position.x = x;
      rider.holder.position.z = z;
      rider.holder.rotation.y = Math.PI / 2;
      rider.update(dt, speed);
    },
  };
}

// ----------------------------------------------------------------
async function init() {
  if (!section || !lab || !canvas) return;
  const url = (n) => `assets/models/${n}.glb`;
  const [towerG, riderA, riderB, ...enemies] = await Promise.all(
    ['tower', 'rider', 'rider', 'knight', 'undead', 'archer', 'captain'].map((n) => load(url(n)))
  );

  const renderer = makeRenderer(canvas, true);
  const scene = new THREE.Scene();
  scene.fog = new THREE.Fog(0x0e0a17, 20, 40);
  scene.add(new THREE.HemisphereLight(0xffffff, 0x4a3a6a, 1.6));
  const key = new THREE.DirectionalLight(0xfff0dc, 2.6);
  key.position.set(-6, 12, 8);
  scene.add(key);
  const rim = new THREE.DirectionalLight(0x6fe3e8, 1.4);
  rim.position.set(5, 6, -10);
  scene.add(rim);
  const floor = new THREE.Mesh(new THREE.CircleGeometry(30, 64), new THREE.MeshStandardMaterial({ color: 0x1b1530, roughness: 1 }));
  floor.rotation.x = -Math.PI / 2;
  scene.add(floor);
  const grid = new THREE.GridHelper(40, 40, 0x3a2f5c, 0x2a2144);
  grid.material.transparent = true;
  grid.material.opacity = 0.5;
  grid.position.y = 0.005;
  scene.add(grid);

  const groups = [new THREE.Group(), new THREE.Group(), new THREE.Group()];
  groups.forEach((g) => scene.add(g));
  const acts = [
    buildSpeed(groups[0], { holder: prep(towerG.scene, 3.6) }, enemies.map((g) => makeWalker(g, 1.7)), $('#fixClock')),
    buildBalance(groups[1], makeRider(riderA)),
    buildStuck(groups[2], makeRider(riderB)),
  ];
  const cams = [
    { pos: new THREE.Vector3(0.6, 7.2, 13.5), look: new THREE.Vector3(0.6, 0.9, 0) },
    { pos: new THREE.Vector3(1.0, 6.4, 11.6), look: new THREE.Vector3(1.0, 0.7, 0) },
    { pos: new THREE.Vector3(-0.4, 7.0, 13.2), look: new THREE.Vector3(0, 0.6, 0) },
  ];
  const camera = new THREE.PerspectiveCamera(34, 16 / 10, 0.1, 100);
  camera.position.copy(cams[0].pos);
  const look = cams[0].look.clone();

  let mode = -1;
  const readMode = () => {
    let n = 1;
    section.querySelectorAll('.fix.stepped.on').forEach((el) => { n = Math.max(n, Number(el.dataset.step)); });
    if (n - 1 === mode) return;
    mode = n - 1;
    groups.forEach((g, i) => { g.visible = i === mode; });
    lab.dataset.act = String(n);
    acts[mode].enter();
  };
  const watcher = new MutationObserver(readMode);
  section.querySelectorAll('.fix.stepped').forEach((el) => watcher.observe(el, { attributes: true, attributeFilter: ['class'] }));
  readMode();

  // the controls belong to the stage: using them must not advance the slide
  ['click', 'pointerdown', 'touchstart', 'touchend'].forEach((ev) => lab.addEventListener(ev, (e) => e.stopPropagation()));
  lab.addEventListener('keydown', (e) => e.stopPropagation());
  lab.addEventListener('pointerup', () => { if (document.activeElement && lab.contains(document.activeElement)) document.activeElement.blur(); });

  section.classList.add('has3d');
  const state = { k: 0 };
  let active = false, last = 0;
  const frame = (now) => {
    if (!active) return;
    const dt = Math.max(0, Math.min(0.05, (now - last) / 1000));
    last = now;
    fit(renderer, canvas, camera, state);
    acts[mode].update(dt);
    const k = 1 - Math.exp(-4 * dt);
    camera.position.lerp(cams[mode].pos, k);
    look.lerp(cams[mode].look, k);
    camera.lookAt(look);
    renderer.render(scene, camera);
    requestAnimationFrame(frame);
  };
  whenActive(section, (on) => {
    if (on && !active) {
      active = true;
      state.k = 0;
      last = performance.now();
      if (mode >= 0) acts[mode].enter();
      requestAnimationFrame(frame);
    } else if (!on) {
      active = false;
    }
  });

  // debug hooks for checking the stage without looking at it
  window.__fixLab = {
    acts, groups, get mode() { return mode; },
    step(seconds) { for (let s = 0; s < seconds; s += 1 / 30) acts[mode].update(1 / 30); },
    probe: () => probe(renderer, scene, camera, canvas),
  };
}

init().catch((e) => console.warn('fix 3D unavailable', e));
})();
