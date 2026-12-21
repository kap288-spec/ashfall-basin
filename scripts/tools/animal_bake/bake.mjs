#!/usr/bin/env node
// Bakes the game's animals from the procedural-animals library (see README.md):
//
//   node bake.mjs                 every model in models.mjs
//   node bake.mjs wolf_grey ...   only these
//   node bake.mjs --out <dir>     somewhere else than art/models/animals/
//
// For each model: builds the individual, records its clips with the library's own motion engine
// (clips.mjs), and writes <model>.glb (skinned mesh, skeleton, coat data, clips) and <model>.json
// (clip list, loop speeds, bone names, size) for the game's BakedAnimalBody.
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import { createAnimal, loadSpecies } from 'procedural-animals';
import { MODELS } from './models.mjs';
import { recordClips } from './clips.mjs';
import { writeAnimalGlb } from './export_glb.mjs';
import { withPoseHook } from './poses.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
let outDir = path.resolve(here, '../../../art/models/animals');
const names = [];
for (let i = 0; i < args.length; i++) {
  if (args[i] === '--out') outDir = path.resolve(args[++i]);
  else names.push(args[i]);
}
const todo = names.length ? names : Object.keys(MODELS);
fs.mkdirSync(outDir, { recursive: true });

const LIB_VERSION = JSON.parse(fs.readFileSync(path.join(here, 'node_modules/procedural-animals/package.json'), 'utf8'));

for (const name of todo) {
  const def = MODELS[name];
  if (!def) { console.error(`unknown model ${name}; known: ${Object.keys(MODELS).join(', ')}`); process.exit(1); }
  const t0 = Date.now();
  const species = withPoseHook(await loadSpecies(def.species));
  const opts = { seed: def.seed, quality: def.quality, variant: def.variant, sex: def.sex, age: def.age, overrides: def.overrides, worker: false };
  // breathing is done by the game (it follows the animal's stress), so the clips hold the chest still
  const make = async () => {
    const a = await createAnimal(species, opts);
    if (a.motion.cfg?.breath) { a.motion.cfg.breath.amp = 0; a.motion.cfg.breath.pantAmp = 0; }
    return a;
  };
  const first = await make();
  def.render = species.render;
  const { clips, meta } = await recordClips(def, make);
  for (const c of clips) {
    const bad = c.frames.findIndex((f) => f.some((x) => !Number.isFinite(x)));
    if (bad >= 0) throw new Error(`${name}: clip ${c.name} has a non-finite bone matrix at frame ${bad}`);
  }
  const data = first.data;
  const { bytes, skel, stats } = writeAnimalGlb({ name, data, skeleton: first.render.skeleton, clips, scale: def.scale, forceLeaf: meta.breath || [], recolor: def.recolor });
  fs.writeFileSync(path.join(outDir, name + '.glb'), bytes);
  const json = describe(name, def, data, clips, meta, skel, stats);
  fs.writeFileSync(path.join(outDir, name + '.json'), JSON.stringify(json, null, '\t') + '\n');
  first.dispose();
  console.log(`${name}: ${stats.vertices} vertices, ${stats.triangles} triangles, ${stats.bones} bones, ${clips.length} clips, `
    + `${(bytes.length / 1048576).toFixed(1)} MB, ${((Date.now() - t0) / 1000).toFixed(1)} s`);
}

/** The model's sidecar: what the game needs to drive it. */
function describe(name, def, data, clips, meta, skel, stats) {
  const s = def.scale;
  const J = data.joints;
  const j = (k) => (J[k] ? [-J[k][0] * s, J[k][1] * s, -J[k][2] * s] : null);
  let minY = Infinity, maxY = -Infinity, minZ = Infinity, maxZ = -Infinity, maxX = 0;
  for (let i = 0; i < data.nV; i++) {
    const x = Math.abs(data.pos[i * 3]) * s, y = data.pos[i * 3 + 1] * s, z = -data.pos[i * 3 + 2] * s;
    minY = Math.min(minY, y); maxY = Math.max(maxY, y); minZ = Math.min(minZ, z); maxZ = Math.max(maxZ, z); maxX = Math.max(maxX, x);
  }
  const clipList = clips.map((c) => {
    const out = { name: c.name, loop: !!c.loop, length: +(c.dt * (c.frames.length - 1)).toFixed(4) };
    if (c.speed !== undefined) out.speed = +(c.speed * s).toFixed(4);
    if (c.gait) out.gait = c.gait;
    if (c.style) out.style = c.style;
    if (c.kind) out.kind = c.kind;
    return out;
  });
  return {
    model: name,
    source: {
      library: 'procedural-animals', version: LIB_VERSION.version, commit: 'c95ae49346aa8e140a924376cec6cf0073d99512',
      species: def.species, variant: data.params.variant ?? def.variant ?? null, sex: data.params.sex ?? null,
      seed: def.seed, quality: def.quality, scale: s,
    },
    plan: def.plan || 'quadruped',
    stats,
    size: {
      length: +(maxZ - minZ).toFixed(3), height: +(maxY - minY).toFixed(3), width: +(2 * maxX).toFixed(3),
      front_z: +minZ.toFixed(3), back_z: +maxZ.toFixed(3), fit: def.fit !== false,
    },
    bones: {
      root: 'root', head: meta.head || 'head', neck: meta.neck || [], jaw: meta.jaw || null,
      breath: skel.bones.filter((b) => b.leaf && meta.breath && meta.breath.includes(b.name.replace(/_skin$/, ''))).map((b) => b.name),
      feet: meta.feet || [],
    },
    joints: { head: j(meta.headJoint || 'occiput'), nose: j(meta.noseJoint || 'nose') },
    center_z: +centerZ(data, meta, s).toFixed(3),
    render: renderHints(def),
    poses: poseMap(def, clips),
    clips: clipList,
  };
}

/** Middle of the body along its length (between the girdles), for lining it up with the old model. */
function centerZ(data, meta, s) {
  const zs = (meta.center || []).map((name) => data.bones.find((b) => b.name === name)).filter(Boolean)
    .map((b) => -data.joints[b.headJ][2] * s);
  return zs.length ? zs.reduce((a, b) => a + b, 0) / zs.length : 0;
}

/** The coat shader's per-species settings (the library's species.render hints). */
function renderHints(def) {
  const r = def.render || {};
  return { mark_color: r.markColor || [0.016, 0.0105, 0.0075], nose_tint: Math.max(r.noseTint || 0, r.leatherTint || 0) };
}

/**
 * Our poses this model has clips for: a posture clip (with _in / _out when recorded), a one-shot
 * clip, or a locomotion style. A pose is named after its clip. Poses not listed fall back to the nearest one in the game
 * (BakedPoseMap).
 */
function poseMap(def, clips) {
  const names = new Set(clips.map((c) => c.name));
  const out = {};
  for (const style of Object.keys(def.styles || {})) out[style] = { style };
  for (const [name, pd] of Object.entries(def.poses || {})) {
    if (!names.has(name)) continue;
    const e = { clip: name };
    if (pd.once) e.once = true;
    if (names.has(name + '_in')) e.in = name + '_in';
    if (names.has(name + '_out')) e.out = name + '_out';
    if (pd.style) e.style = pd.style;
    out[name] = e;
  }
  // Birds and snakes record their poses in their own clip lists (clips_bird.mjs, clips_snake.mjs).
  for (const c of clips) {
    if (out[c.name] || (c.kind !== 'main' && c.kind !== 'once')) continue;
    const e = { clip: c.name };
    if (c.kind === 'once') e.once = true;
    if (names.has(c.name + '_in')) e.in = c.name + '_in';
    if (names.has(c.name + '_out')) e.out = c.name + '_out';
    out[c.name] = e;
  }
  for (const [name, target] of Object.entries(def.alias || {})) if (out[target]) out[name] = out[target];
  return out;
}
