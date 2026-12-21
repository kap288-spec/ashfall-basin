// Records an animal's skeleton while the library's own motion engine drives it: every bone's
// matrix relative to a root frame (the animal's ground point and heading, so the clip plays in
// place), sampled at the simulation rate. Loops are cut on whole gait cycles and closed so the
// last frame equals the first.
import * as THREE from 'three';

export const SIM_HZ = 120;
export const CLIP_FPS = 30;

const _root = new THREE.Matrix4();
const _inv = new THREE.Matrix4();
const _m = new THREE.Matrix4();

/** Steps the animal `seconds` without recording. */
export function run(animal, seconds, each = null) {
  const n = Math.round(seconds * SIM_HZ);
  for (let i = 0; i < n; i++) {
    if (each) each(i / SIM_HZ);
    animal.update(1 / SIM_HZ);
  }
}

/**
 * The root frame of the current state: the ground point under the animal and its heading, or a
 * fixed frame (`fixed`: { x, y, z, heading }) for clips recorded about one spot.
 */
function rootMatrix(animal, fixed, keepY) {
  if (fixed) {
    _root.makeRotationY(fixed.heading);
    _root.setPosition(fixed.x, fixed.y, fixed.z);
    return _root;
  }
  const p = animal.position;
  _root.makeRotationY(animal.heading);
  _root.setPosition(p.x, keepY ? 0 : p.y, p.z);
  return _root;
}

/** One sample: Float32Array of bone matrices (16 per bone) relative to the root frame. */
export function sample(animal, fixed = null, keepY = true) {
  const bones = animal.render.skeleton.bones;
  const out = new Float32Array(bones.length * 16);
  _inv.copy(rootMatrix(animal, fixed, keepY)).invert();
  for (let i = 0; i < bones.length; i++) {
    _m.multiplyMatrices(_inv, bones[i].matrixWorld);
    out.set(_m.elements, i * 16);
  }
  return out;
}

/**
 * Records `seconds` of motion at CLIP_FPS. `each(t)` runs before every simulation step (to steer
 * or play actions at given times).
 */
export function recordClip(animal, seconds, { each = null, fixed = null, keepY = true } = {}) {
  const frames = [];
  const per = SIM_HZ / CLIP_FPS;
  const n = Math.round(seconds * SIM_HZ);
  for (let i = 0; i <= n; i++) {
    if (i % per === 0) frames.push(sample(animal, fixed, keepY));
    if (i === n) break;
    if (each) each(i / SIM_HZ);
    animal.update(1 / SIM_HZ);
  }
  return { frames, dt: 1 / CLIP_FPS, loop: false };
}

/**
 * Records a seamless loop. `phase()` returns a value in [0, 1) that wraps once per cycle (a gait's
 * stride phase); `cycles` whole cycles are kept. Without a phase function the loop is `period`
 * seconds long. The window is resampled to whole frames near CLIP_FPS and closed (see closeLoop).
 */
export function recordLoop(animal, { phase = null, cycles = 1, period = 2, each = null, fixed = null, keepY = true, maxSeconds = 20 } = {}) {
  const fine = [];
  const times = [];
  let t = 0;
  let wraps = [];
  let prev = phase ? phase() : 0;
  const dt = 1 / SIM_HZ;
  fine.push(sample(animal, fixed, keepY));
  times.push(0);
  while (t < maxSeconds) {
    if (each) each(t);
    animal.update(dt);
    t += dt;
    fine.push(sample(animal, fixed, keepY));
    times.push(t);
    if (phase) {
      const ph = phase();
      if (ph < prev - 0.5) {
        const a = 1 - prev, b = ph;
        wraps.push(t - dt + dt * (a / Math.max(a + b, 1e-9)));
        if (wraps.length > cycles) break;
      }
      prev = ph;
    } else if (t >= period) {
      wraps = [0, period];
      break;
    }
  }
  if (phase && wraps.length <= cycles) throw new Error('no gait cycle found (is the animal moving?)');
  const t0 = wraps[0];
  const T = wraps[phase ? cycles : 1] - t0;
  const m = Math.max(2, Math.round(T * CLIP_FPS));
  const frames = [];
  for (let i = 0; i <= m; i++) frames.push(interpolate(fine, times, t0 + (i * T) / m));
  return { frames, dt: T / m, loop: true, period: T };
}

const _pa = new THREE.Vector3(), _pb = new THREE.Vector3(), _sa = new THREE.Vector3(), _sb = new THREE.Vector3();
const _qa = new THREE.Quaternion(), _qb = new THREE.Quaternion();
const _ma = new THREE.Matrix4(), _mb = new THREE.Matrix4();

function interpolate(fine, times, t) {
  let i = Math.min(Math.floor(t * SIM_HZ), times.length - 2);
  while (i > 0 && times[i] > t) i--;
  while (i < times.length - 2 && times[i + 1] < t) i++;
  const u = Math.min(1, Math.max(0, (t - times[i]) / (times[i + 1] - times[i])));
  const a = fine[i], b = fine[i + 1];
  const out = new Float32Array(a.length);
  for (let k = 0; k < a.length; k += 16) {
    _ma.fromArray(a, k).decompose(_pa, _qa, _sa);
    _mb.fromArray(b, k).decompose(_pb, _qb, _sb);
    _pa.lerp(_pb, u); _qa.slerp(_qb, u); _sa.lerp(_sb, u);
    _ma.compose(_pa, _qa, _sa).toArray(out, k);
  }
  return out;
}
