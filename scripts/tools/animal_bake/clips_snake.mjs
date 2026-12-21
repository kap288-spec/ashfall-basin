// Snake clips (the rattlesnake): see clips.mjs. The game's rattlesnake never crawls: it lies in a
// resting coil, rises into the defensive S (alert), rattles, and strikes forward. Every clip is
// taken about one fixed frame, the centre of the coil facing forward, so the clips line up. Each
// clip starts from a fresh snake that crawls into the same coil (same seed, same steps).
import * as THREE from 'three';
import { run, recordClip, recordLoop } from './recorder.mjs';

const SETTLE = 14; // seconds to crawl into the coil and settle

async function coiled(make) {
  const a = await make();
  a.stop();
  a.play('coil');
  run(a, SETTLE);
  // the frame: the middle of the coil, facing library +z (the game's forward)
  const bones = a.render.skeleton.bones;
  const c = new THREE.Vector3(), p = new THREE.Vector3();
  let n = 0;
  for (const b of bones) {
    if (!b.name.startsWith('spine')) continue;
    c.add(p.setFromMatrixPosition(b.matrixWorld)); n++;
  }
  c.divideScalar(Math.max(1, n));
  const frame = { x: c.x, y: 0, z: c.z, heading: 0 };
  const ahead = new THREE.Vector3(c.x, 0.25, c.z + 3);
  a.lookAt(ahead);
  run(a, 1.0);
  return { a, frame, ahead };
}

export async function snakeClips(def, make) {
  const clips = [];
  const rattle = (a, on) => { a.motion.cfg.rattle = on; };
  // resting coil: tongue flicks, small head moves (the standing "gait")
  {
    const { a, frame } = await coiled(make);
    const c = recordLoop(a, { period: 5, fixed: frame });
    clips.push({ ...c, name: 'idle', gait: 'idle', speed: 0 });
    a.dispose();
  }
  // alert: the forebody rises into the S and watches, quiet
  {
    const { a, frame, ahead } = await coiled(make);
    rattle(a, false);
    a.play('sit');
    const each = () => a.lookAt(ahead);
    clips.push({ ...recordClip(a, 1.6, { fixed: frame, each }), name: 'alert_in', kind: 'in' });
    clips.push({ ...recordLoop(a, { period: 3, fixed: frame, each }), name: 'alert', kind: 'main' });
    a.dispose();
  }
  // rattle: from the alert S, the tail comes up and buzzes
  {
    const { a, frame, ahead } = await coiled(make);
    rattle(a, false);
    a.play('sit');
    const each = () => a.lookAt(ahead);
    run(a, 3.0, each);
    rattle(a, true);
    clips.push({ ...recordClip(a, 1.0, { fixed: frame, each }), name: 'rattle_in', kind: 'in' });
    clips.push({ ...recordLoop(a, { period: 2, fixed: frame, each }), name: 'rattle', kind: 'main' });
    a.dispose();
  }
  // strike: from the rattling S, straight ahead, and back into the S
  {
    const { a, frame, ahead } = await coiled(make);
    a.play('sit');
    const each = () => a.lookAt(ahead);
    run(a, 3.0, each);
    a.play('strike', { target: new THREE.Vector3(ahead.x, 0.05, frame.z + 0.9) });
    clips.push({ ...recordClip(a, 1.6, { fixed: frame }), name: 'strike', kind: 'once' });
    a.dispose();
  }
  return {
    clips,
    meta: { head: 'head', neck: [], jaw: 'jaw', breath: [], feet: [], headJoint: null, noseJoint: null, center: [] },
  };
}
