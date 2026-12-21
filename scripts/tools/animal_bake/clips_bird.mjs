// Bird clips (the raven, from the library's crow): see clips.mjs. The raven's own script moves it
// (circling, landing, hopping), so every clip plays in place and the game's speed stays 0: the
// ground idle is the "gait"; flying, gliding, hopping and pecking are posture loops. Flight clips
// are taken about the bird itself (its height above the ground removed).
import * as THREE from 'three';
import { run, recordLoop } from './recorder.mjs';

function quiet(a) {
  const e = a.motion;
  e.idleVariants = false;
  for (const key of Object.keys(e)) {
    const st = e[key];
    if (!key.startsWith('_') || !st || typeof st !== 'object') continue;
    for (const k of ['idleT', 'nextIn', 'variantIn']) if (k in st) st[k] = 1e9;
  }
}

function ahead(a, dist = 20) {
  const h = a.heading, p = a.position;
  return new THREE.Vector3(p.x + Math.sin(h) * dist, p.y + 0.2, p.z + Math.cos(h) * dist);
}

async function grounded(make) {
  const a = await make();
  a.stop();
  run(a, 0.1);
  quiet(a);
  a.lookAt(ahead(a));
  run(a, 1.5, () => quiet(a));
  return a;
}

async function flying(make, action) {
  const a = await make();
  quiet(a);
  const fly = a.gears.fly || 10;
  a.move({ speed: fly, heading: 0 });
  run(a, 8, () => { quiet(a); a.move({ speed: fly, heading: 0 }); });
  a.play(action, { loop: true });
  run(a, 2.5, () => { quiet(a); a.move({ speed: fly, heading: 0 }); });
  return { a, fly };
}

export async function birdClips(def, make) {
  const clips = [];
  // ground idle: weight shifts, head turns
  {
    const a = await grounded(make);
    const look = ahead(a);
    const c = recordLoop(a, { period: 6, each: (t) => { quiet(a); a.lookAt(t < 1 || t > 4 ? look : null); } });
    clips.push({ ...c, name: 'idle', gait: 'idle', speed: 0 });
    a.dispose();
  }
  // hopping in place (the raven script slides it to the next spot)
  {
    const a = await make();
    quiet(a);
    const v = a.gears.hop || 1.2;
    a.move({ speed: v, heading: 0 });
    run(a, 2.5, () => quiet(a));
    const c = recordLoop(a, { phase: () => a.motion.phase, cycles: 2, each: () => { quiet(a); a.move({ speed: v, heading: 0 }); } });
    clips.push({ ...c, name: 'hop', kind: 'main' });
    a.dispose();
  }
  // pecking at the ground
  {
    const a = await grounded(make);
    a.play('eat', { loop: true, duration: 1e9 });
    run(a, 1.0, () => quiet(a));
    const c = recordLoop(a, { period: 4, each: () => quiet(a) });
    clips.push({ ...c, name: 'peck', kind: 'main' });
    a.dispose();
  }
  // flapping flight: whole wingbeats
  {
    const { a, fly } = await flying(make, 'flap');
    const c = recordLoop(a, { phase: () => a.motion.fl.psi, cycles: 2, keepY: false, each: () => { quiet(a); a.move({ speed: fly, heading: 0 }); } });
    clips.push({ ...c, name: 'fly', kind: 'main' });
    a.dispose();
  }
  // gliding: wings held out, small corrections
  {
    const { a, fly } = await flying(make, 'glide');
    const c = recordLoop(a, { period: 2.5, keepY: false, each: () => { quiet(a); a.move({ speed: fly, heading: 0 }); } });
    clips.push({ ...c, name: 'glide', kind: 'main' });
    a.dispose();
  }
  return {
    clips,
    meta: { head: 'head', neck: [], jaw: null, breath: [], feet: [], headJoint: null, noseJoint: null, center: [] },
  };
}
