import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';

// ---- Scène ------------------------------------------------------------------
const container = document.getElementById('scene');
const scene = new THREE.Scene();
scene.fog = new THREE.FogExp2(0x04070d, 0.025);

const camera = new THREE.PerspectiveCamera(55, innerWidth / innerHeight, 0.1, 1000);
camera.position.set(4.5, 4.2, 8.5);

const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setSize(innerWidth, innerHeight);
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
container.appendChild(renderer.domElement);

const controls = new OrbitControls(camera, renderer.domElement);
controls.enableDamping = true;
controls.maxPolarAngle = Math.PI * 0.49;
controls.minDistance = 4;
controls.maxDistance = 28;
controls.target.set(0, 1.2, 0);

scene.add(new THREE.AmbientLight(0x335555, 1.3));
const key = new THREE.PointLight(0x19f0c8, 1.2, 80);
key.position.set(2, 10, 4);
scene.add(key);

const DOME_R = 6;   // rayon de la zone de détection (unités scène)

// ---- Sol + anneaux de proximité (référence, PAS des murs) -------------------
const grid = new THREE.PolarGridHelper(DOME_R, 12, 4, 64, 0x0e3a4a, 0x0e3a4a);
grid.material.opacity = 0.4; grid.material.transparent = true;
scene.add(grid);

// ---- Dôme de détection (zone que le WiFi peut "sentir") ---------------------
const domeGeo = new THREE.SphereGeometry(DOME_R, 40, 24, 0, Math.PI * 2, 0, Math.PI / 2);
const domeWire = new THREE.Mesh(domeGeo, new THREE.MeshBasicMaterial({
  color: 0x19f0c8, wireframe: true, transparent: true, opacity: 0.08
}));
scene.add(domeWire);
const domeGlow = new THREE.Mesh(domeGeo.clone(), new THREE.MeshBasicMaterial({
  color: 0x19f0c8, transparent: true, opacity: 0.04, side: THREE.BackSide
}));
scene.add(domeGlow);

// ---- L'ordinateur au centre -------------------------------------------------
const mac = new THREE.Mesh(
  new THREE.BoxGeometry(1.0, 0.65, 0.75),
  new THREE.MeshStandardMaterial({ color: 0x16323b, emissive: 0x0c7d6a, emissiveIntensity: 0.4, metalness: 0.6, roughness: 0.3 })
);
mac.position.y = 0.32;
scene.add(mac);
const macLabel = makeLabel('cet ordinateur', 0, 1.0, 0, 0.75);
scene.add(macLabel);

// ---- Silhouette de présence (symbolique) ------------------------------------
const human = new THREE.Group();
const humanMats = [];
function part(geo, x, y, z) {
  const m = new THREE.MeshStandardMaterial({
    color: 0xff4d6d, emissive: 0xff4d6d, emissiveIntensity: 0.9,
    transparent: true, opacity: 0
  });
  humanMats.push(m);
  const mesh = new THREE.Mesh(geo, m);
  mesh.position.set(x, y, z);
  human.add(mesh);
  return mesh;
}
part(new THREE.SphereGeometry(0.28, 20, 20), 0, 2.45, 0);              // tête
part(new THREE.CylinderGeometry(0.30, 0.40, 1.15, 16), 0, 1.55, 0);    // torse
part(new THREE.CylinderGeometry(0.10, 0.12, 1.0, 12), -0.18, 0.5, 0);  // jambe G
part(new THREE.CylinderGeometry(0.10, 0.12, 1.0, 12),  0.18, 0.5, 0);  // jambe D
part(new THREE.CylinderGeometry(0.09, 0.09, 0.95, 12), -0.42, 1.6, 0); // bras G
part(new THREE.CylinderGeometry(0.09, 0.09, 0.95, 12),  0.42, 1.6, 0); // bras D
const humanHalo = new THREE.Mesh(
  new THREE.SphereGeometry(0.85, 24, 24),
  new THREE.MeshBasicMaterial({ color: 0xff4d6d, transparent: true, opacity: 0, side: THREE.BackSide })
);
humanHalo.position.y = 1.4; human.add(humanHalo);
const humanLabel = makeLabel('présence (position indicative)', 0, 3.05, 0, 0.7);
humanLabel.material.opacity = 0;
human.add(humanLabel);
human.position.set(0, 0, DOME_R * 0.7);  // placement symbolique, devant le Mac
scene.add(human);

// ---- Aura de détection centrale (pulse selon activité) ----------------------
const aura = new THREE.Mesh(
  new THREE.SphereGeometry(1, 32, 32),
  new THREE.MeshBasicMaterial({ color: 0x19f0c8, transparent: true, opacity: 0.12 })
);
aura.position.y = 0.5; scene.add(aura);

// ---- Ligne de balayage ------------------------------------------------------
const sweepGeo = new THREE.PlaneGeometry(DOME_R, 0.4);
sweepGeo.translate(DOME_R / 2, 0, 0);
const sweep = new THREE.Mesh(sweepGeo, new THREE.MeshBasicMaterial({
  color: 0x19f0c8, transparent: true, opacity: 0.16, side: THREE.DoubleSide
}));
sweep.rotation.x = -Math.PI / 2; sweep.position.y = 0.04;
scene.add(sweep);

// ---- Ondes émises quand mouvement -------------------------------------------
const ripples = [];
function emitRipple() {
  const r = new THREE.Mesh(
    new THREE.RingGeometry(0.4, 0.55, 64),
    new THREE.MeshBasicMaterial({ color: 0xff4d6d, transparent: true, opacity: 0.55, side: THREE.DoubleSide })
  );
  r.rotation.x = -Math.PI / 2; r.position.y = 0.05; r.userData.t = 0;
  scene.add(r); ripples.push(r);
}

// ---- Étiquettes texte -------------------------------------------------------
function makeLabel(text, x, y, z, scale = 1) {
  const c = document.createElement('canvas');
  const ctx = c.getContext('2d');
  ctx.font = '26px ui-monospace, monospace';
  const w = ctx.measureText(text).width + 16;
  c.width = w; c.height = 36;
  ctx.font = '26px ui-monospace, monospace';
  ctx.fillStyle = 'rgba(207,238,232,0.92)';
  ctx.fillText(text, 8, 26);
  const tex = new THREE.CanvasTexture(c);
  const spr = new THREE.Sprite(new THREE.SpriteMaterial({ map: tex, transparent: true }));
  spr.scale.set(w / 36 * 1.0 * scale, 1.0 * scale, 1);
  spr.position.set(x, y, z);
  return spr;
}

// ---- État + polling ---------------------------------------------------------
let activity = 0, presence = false, lastRippleAt = 0, humanVis = 0;
const history = new Array(72).fill(0);
const conn = document.getElementById('conn');
const sparkCtx = document.getElementById('spark').getContext('2d');

async function poll() {
  try {
    const r = await fetch('/state', { cache: 'no-store' });
    const s = await r.json();
    conn.textContent = 'en ligne'; conn.className = 'online';
    updateHud(s);
    activity = (s.activity || 0) / 100;
    presence = !!s.presence;
    history.push(s.activity || 0); history.shift();
    drawSpark();
  } catch (e) {
    conn.textContent = 'hors-ligne'; conn.className = 'offline';
  }
}
setInterval(poll, 200);
poll();

function updateHud(s) {
  const badge = document.getElementById('state-badge');
  if (!s.baselineReady) { badge.textContent = 'CALIBRATION…'; badge.className = 'badge calib'; }
  else if (s.presence) { badge.textContent = 'PRÉSENCE / MOUVEMENT'; badge.className = 'badge present'; }
  else { badge.textContent = 'AUCUNE PRÉSENCE'; badge.className = 'badge empty'; }
  document.getElementById('activity-bar').style.width = (s.activity || 0) + '%';
  document.getElementById('activity-val').textContent = s.activity || 0;
  document.getElementById('rssi').textContent = s.rssi || '—';
  document.getElementById('baseline').textContent = s.baselineRssi || '—';
  document.getElementById('noise').textContent = s.noise || '—';
  if (s.monitorMode) {
    document.getElementById('sniff-row').classList.remove('hidden');
    document.getElementById('sniffed').textContent = s.sniffedDevices || 0;
  }
}

function drawSpark() {
  const w = 216, h = 40; sparkCtx.clearRect(0, 0, w, h);
  sparkCtx.beginPath();
  history.forEach((v, i) => {
    const x = i / (history.length - 1) * w;
    const y = h - (v / 100) * (h - 4) - 2;
    i === 0 ? sparkCtx.moveTo(x, y) : sparkCtx.lineTo(x, y);
  });
  sparkCtx.strokeStyle = presence ? '#ff4d6d' : '#19f0c8';
  sparkCtx.lineWidth = 1.5; sparkCtx.stroke();
}

// ---- Boucle de rendu --------------------------------------------------------
const clock = new THREE.Clock();
function animate() {
  requestAnimationFrame(animate);
  const dt = clock.getDelta();
  const t = clock.elapsedTime;

  sweep.rotation.z -= dt * 0.8;

  // aura centrale (autour du Mac, volontairement discrète)
  const target = 0.8 + activity * 1.2;
  aura.scale.setScalar(THREE.MathUtils.lerp(aura.scale.x, target, 0.1) * (1 + Math.sin(t * 4) * 0.04));
  aura.material.opacity = 0.05 + activity * 0.14;
  aura.material.color.setHex(presence ? 0xff4d6d : 0x19f0c8);

  // dôme réagit
  domeGlow.material.opacity = 0.03 + activity * 0.12;
  domeWire.material.color.setHex(presence ? 0xff6d86 : 0x19f0c8);

  // mac
  mac.material.emissive.setHex(presence ? 0xff4d6d : 0x0c7d6a);
  mac.material.emissiveIntensity = 0.4 + activity * 0.7;

  // silhouette : apparition/disparition douce + agitation selon activité
  humanVis = THREE.MathUtils.lerp(humanVis, presence ? 1 : 0, 0.06);
  for (const m of humanMats) m.opacity = humanVis * (0.55 + activity * 0.4);
  humanHalo.material.opacity = humanVis * (0.10 + activity * 0.18);
  humanLabel.material.opacity = humanVis;
  const bob = Math.sin(t * (3 + activity * 6)) * 0.04 * (0.4 + activity);
  human.position.y = bob;
  human.rotation.y += dt * 0.2 * activity;          // léger mouvement (non géolocalisé)
  human.scale.setScalar(0.7 + humanVis * 0.3);

  // ondes
  if (presence && t - lastRippleAt > Math.max(0.35, 1.2 - activity)) { emitRipple(); lastRippleAt = t; }
  for (let i = ripples.length - 1; i >= 0; i--) {
    const r = ripples[i]; r.userData.t += dt;
    r.scale.setScalar(1 + r.userData.t * 6);
    r.material.opacity = Math.max(0, 0.55 - r.userData.t * 0.45);
    if (r.material.opacity <= 0) { scene.remove(r); ripples.splice(i, 1); }
  }

  controls.update();
  renderer.render(scene, camera);
}
animate();

addEventListener('resize', () => {
  camera.aspect = innerWidth / innerHeight;
  camera.updateProjectionMatrix();
  renderer.setSize(innerWidth, innerHeight);
});
