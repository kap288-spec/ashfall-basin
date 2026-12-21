// What to record for each model, and how: locomotion loops at the gait speeds, the same loops in
// a style (charging, fleeing, crouched), and posture clips (an entry, a held loop, an exit).
// Everything is driven through the library's public API (move, play, lookAt, update) plus our
// pose layer (poses.mjs).
import * as THREE from 'three';
import { run, recordClip, recordLoop } from './recorder.mjs';
import { POSES, setPose } from './poses.mjs';
import { birdClips } from './clips_bird.mjs';
import { snakeClips } from './clips_snake.mjs';

/** Keeps the library's automatic idle behaviours (howls, sniffs, lying down...) from starting. */
export function quiet(animal) {
  const e = animal.motion;
  e.idleVariants = false;
  for (const key of Object.keys(e)) {
    if (!key.startsWith('_') || key.startsWith('_ash')) continue;
    const st = e[key];
    if (!st || typeof st !== 'object') continue;
    for (const k of ['idleT', 'howlIn', 'restAt', 'variantIn', 'nextIn', 'cudT', 'lookStandT']) if (k in st) st[k] = 1e9;
    if (st.graze && typeof st.graze === 'object') st.graze.checkIn = 1e9;
  }
}

/** A point straight ahead at head height, to keep the head (and its idle glances) facing forward. */
function ahead(animal, dist = 30) {
  const h = animal.heading, p = animal.position;
  return new THREE.Vector3(p.x + Math.sin(h) * dist, p.y + 0.8 * (animal.params.size || 1), p.z + Math.cos(h) * dist);
}

/** A fresh animal standing still, settled, with its idle behaviours off. */
async function standing(make, settle = 1.5) {
  const a = await make();
  a.stop();
  run(a, 0.1);
  quiet(a);
  a.lookAt(ahead(a));
  run(a, settle);
  quiet(a);
  return a;
}

function speedDuring(a, fn) {
  let sum = 0, n = 0;
  const r = fn((t) => { sum += a.speed; n++; });
  r.speed = sum / Math.max(1, n);
  return r;
}

/** Locomotion loop at `speed` (library m/s), optionally forcing a gait and holding a style pose. */
async function locoLoop(make, { speed, gait, pose }) {
  const a = await make();
  run(a, 0.1);
  quiet(a);
  a.motion.cfg.stride.vary = 0; // identical strides: a clean loop
  if (pose) setPose(a, pose);
  a.move({ speed, heading: 0, gait });
  run(a, 3.5, () => quiet(a));
  const phase = () => a.motion.phase;
  // cycles: whole strides, at least ~0.8 s of them
  const f = a.motion.gait?.f || 1;
  const cycles = Math.max(1, Math.ceil(0.8 * f));
  const clip = speedDuring(a, (tick) => recordLoop(a, { phase, cycles, each: (t) => { tick(t); a.move({ speed, heading: 0, gait }); } }));
  a.dispose();
  return clip;
}

/** The idle loop: breathing is done in the game, so this is weight shifts and glances. */
async function idleLoop(make, seconds = 8) {
  const a = await standing(make, 2.0);
  a.motion.cfg.actions = { ...a.motion.cfg.actions, idle: { ...(a.motion.cfg.actions?.idle || {}), restep: false } };
  const look = ahead(a);
  const clip = recordLoop(a, { period: seconds, each: (t) => { quiet(a); a.lookAt(t < 1 || t > seconds - 2.2 ? look : null); } });
  a.dispose();
  return clip;
}

/**
 * A posture: from standing (or from `from`), start it (a library action and / or one of our poses),
 * record its entry, a held loop, and its exit back to standing.
 */
async function postureClips(make, name, def) {
  const a = await standing(make);
  const look = ahead(a);
  const out = [];
  const steer = () => { quiet(a); if (!def.noLook) a.lookAt(look); };
  if (def.from) {
    await Promise.resolve();
    a.play(def.from.action, def.from.opts || {});
    if (def.from.pose) setPose(a, POSES[def.from.pose]);
    run(a, def.from.settle ?? 2.5, steer);
  }
  const start = () => {
    if (def.action) a.play(def.action, def.opts || {});
    if (def.pose) setPose(a, POSES[def.pose]);
  };
  if (def.once) {
    if (def.fromRun) {
      // (a running start: the action begins from the gallop, and the clip from its airborne part)
      const go = () => { quiet(a); a.move({ speed: def.fromRun, heading: 0 }); };
      run(a, 3.0, go);
      start();
      const layer = a.motion.actionsLayer;
      const airborne = () => layer.oneshots.some((x) => x.name === def.action && x.phase === 'air');
      for (let i = 0; i < 600 && !airborne(); i++) run(a, 1 / 120, go);
    } else start();
    const c = recordClip(a, def.once, { each: def.fromRun ? () => quiet(a) : steer, keepY: false });
    out.push({ ...c, name, kind: 'once' });
    a.dispose();
    return out;
  }
  start();
  const inLen = def.in ?? 0.8;
  const c1 = recordClip(a, inLen, { each: steer });
  out.push({ ...c1, name: name + '_in', kind: 'in' });
  const c2 = recordLoop(a, { period: def.loop ?? 3, each: steer });
  out.push({ ...c2, name, kind: 'main' });
  if (def.out) {
    if (def.action) a.stopAction(def.action);
    if (def.pose) setPose(a, null);
    if (def.from && !def.outToFrom) { a.stopAction(def.from.action); setPose(a, null); }
    const c3 = recordClip(a, def.out, { each: steer });
    out.push({ ...c3, name: name + '_out', kind: 'out' });
  }
  a.dispose();
  return out;
}

/** All clips of a model; meta holds bone names for the game. */
export async function recordClips(def, make) {
  if (def.plan === 'bird') return birdClips(def, make);
  if (def.plan === 'snake') return snakeClips(def, make);
  const clips = [];
  const idle = await idleLoop(make);
  clips.push({ ...idle, name: 'idle', gait: 'idle', style: '', speed: 0 });
  for (const [gait, speed] of Object.entries(def.loco)) {
    const c = await locoLoop(make, { speed, gait: def.forceGait?.[gait] });
    clips.push({ ...c, name: gait, gait, style: '' });
  }
  for (const [style, sd] of Object.entries(def.styles || {})) {
    for (const gait of sd.gaits) {
      const speed = sd.speeds?.[gait] ?? def.loco[gait];
      if (gait === 'idle') {
        const a = await standing(make);
        setPose(a, POSES[sd.pose]);
        run(a, 1.2, () => quiet(a));
        const c = recordLoop(a, { period: 3, each: () => quiet(a) });
        a.dispose();
        clips.push({ ...c, name: style + '_idle', gait: 'idle', style, speed: 0 });
        continue;
      }
      const c = await locoLoop(make, { speed, gait: def.forceGait?.[gait], pose: POSES[sd.pose] });
      clips.push({ ...c, name: style + '_' + gait, gait, style });
    }
  }
  for (const [name, pd] of Object.entries(def.poses || {})) {
    for (const c of await postureClips(make, name, pd)) clips.push(c);
  }
  return {
    clips,
    meta: {
      head: 'head', neck: ['neck1', 'neck2'], jaw: 'jaw', breath: ['spine3', 'chest'],
      feet: ['fpawL', 'fpawR', 'hpawL', 'hpawR'], headJoint: 'occiput', noseJoint: 'nose', center: ['pelvis', 'chest'],
    },
  };
}
