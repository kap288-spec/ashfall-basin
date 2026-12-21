// Turns a built individual (the library's packed build data), its skeleton and recorded clips into
// a .glb for Godot:
//
//  - Space: the library faces +Z, Godot's models face -Z, so everything turns half a turn about Y;
//    `scale` sizes the animal for the game (translations and vertices scale, rotations do not).
//  - Skeleton: a `root` bone at the ground point, then the library's bones in its own hierarchy.
//    The library writes bone matrices directly and a few bones carry a local scale (lumbar
//    compression, and breathing if it was on); scale must not reach their children in Godot, so
//    every scaled bone gets a leaf `<name>_skin` that takes its skin weights and its scale.
//  - Coat: the library's coat shader is three.js only. Its per-vertex inputs are carried over as
//    vertex data for our own shader (art/shaders/animals/): COLOR = base tint (linear rgb) + pattern
//    strength, UV = (pattern SDF, mark SDF), UV2 = (fur length, material id), CUSTOM0 = pattern
//    colour + seam fade, CUSTOM1 = surface params (gloss, feature size, agouti, undercoat), TANGENT =
//    the hair flow (comb).
//  - Eyes: a small sphere per eye, rigid on the head, with eye-space coordinates for the eye shader.
import * as THREE from 'three';
import { GlbWriter } from './glb.mjs';

const TURN = new THREE.Matrix4().makeRotationY(Math.PI);
const SCALE_EPS = 2e-4;

/** World (model-space) matrix converted to the export space: turned, translation scaled. */
function convert(m, scale, out = new THREE.Matrix4()) {
  out.multiplyMatrices(TURN, m);
  out.elements[12] *= scale;
  out.elements[13] *= scale;
  out.elements[14] *= scale;
  return out;
}

const _p = new THREE.Vector3(), _q = new THREE.Quaternion(), _s = new THREE.Vector3();
const ONE = new THREE.Vector3(1, 1, 1);

function stripScale(m, out) {
  m.decompose(_p, _q, _s);
  return out.compose(_p, _q, ONE);
}

/**
 * Builds the export skeleton: bone list with parents, which library bones need a skin leaf, and
 * the bind (rest) matrices in export space.
 */
export function exportSkeleton(data, skeleton, clips, scale, forceLeaf = []) {
  const nLib = data.bones.length;
  const scaled = data.bones.map((b) => forceLeaf.includes(b.name));
  const m = new THREE.Matrix4();
  for (const clip of clips) {
    for (const f of clip.frames) {
      for (let i = 0; i < nLib; i++) {
        if (scaled[i]) continue;
        m.fromArray(f, i * 16).decompose(_p, _q, _s);
        if (Math.abs(_s.x - 1) > SCALE_EPS || Math.abs(_s.y - 1) > SCALE_EPS || Math.abs(_s.z - 1) > SCALE_EPS) scaled[i] = true;
      }
    }
  }
  const index = Object.fromEntries(data.bones.map((b, i) => [b.name, i]));
  const bones = [{ name: 'root', parent: -1, lib: -1 }];
  for (let i = 0; i < nLib; i++) {
    const b = data.bones[i];
    bones.push({ name: b.name, parent: b.parent === null || b.parent === undefined ? 0 : index[b.parent] + 1, lib: i });
  }
  const skinBone = data.bones.map((_, i) => i + 1);
  for (let i = 0; i < nLib; i++) {
    if (!scaled[i]) continue;
    skinBone[i] = bones.length;
    bones.push({ name: data.bones[i].name + '_skin', parent: i + 1, lib: i, leaf: true });
  }
  const bind = bones.map((b) => (b.lib < 0 ? new THREE.Matrix4() : convert(skeleton.bind[b.lib], scale)));
  return { bones, bind, skinBone };
}

/** Local TRS per export bone for one recorded frame (Float32Array of library bone matrices). */
function frameLocals(frame, skel, scale) {
  const { bones } = skel;
  const world = bones.map(() => new THREE.Matrix4());
  const leafScale = bones.map(() => null);
  const m = new THREE.Matrix4(), c = new THREE.Matrix4();
  for (let k = 1; k < bones.length; k++) {
    const b = bones[k];
    if (b.leaf) continue;
    m.fromArray(frame, b.lib * 16);
    convert(m, scale, c);
    c.decompose(_p, _q, _s);
    world[k].compose(_p, _q, ONE);
  }
  for (let k = 1; k < bones.length; k++) {
    const b = bones[k];
    if (!b.leaf) continue;
    m.fromArray(frame, b.lib * 16).decompose(_p, _q, _s);
    leafScale[k] = _s.clone();
    world[k].copy(world[b.parent]);
  }
  const out = [];
  const inv = new THREE.Matrix4(), local = new THREE.Matrix4();
  for (let k = 0; k < bones.length; k++) {
    const b = bones[k];
    if (b.parent < 0) { out.push({ t: new THREE.Vector3(), r: new THREE.Quaternion(), s: ONE.clone() }); continue; }
    inv.copy(world[b.parent]).invert();
    local.multiplyMatrices(inv, world[k]);
    const t = new THREE.Vector3(), r = new THREE.Quaternion(), s = new THREE.Vector3();
    local.decompose(t, r, s);
    out.push({ t, r: r.normalize(), s: leafScale[k] || ONE.clone() });
  }
  return out;
}

/** Makes a loop seamless: the end's mismatch with the start is spread over the clip. */
function closeLoop(tracks) {
  const n = tracks.length;
  if (n < 2) return;
  const first = tracks[0], last = tracks[n - 1];
  for (let k = 0; k < first.length; k++) {
    const dt = first[k].t.clone().sub(last[k].t);
    const ds = first[k].s.clone().sub(last[k].s);
    const dq = first[k].r.clone().multiply(last[k].r.clone().invert());
    for (let i = 1; i < n; i++) {
      const u = i / (n - 1);
      const f = tracks[i][k];
      f.t.addScaledVector(dt, u);
      f.s.addScaledVector(ds, u);
      const q = new THREE.Quaternion().slerp(dq, u);
      f.r.premultiply(q).normalize();
    }
  }
}

/** Mesh attributes in export space (see the header for the layout). */
/**
 * Recolours the fur (material 0) by rules: { bones: [names] or a RegExp, region(x, y, z) -> 0..1
 * (library bind position, metres), mul: [r, g, b] or set: [r, g, b] (linear) }. A rule's weight is
 * the vertex's skin weight on its bones (times its region, when given), so borders stay soft.
 */
function recolor(data, rules) {
  if (!rules || !rules.length) return;
  const names = data.bones.map((b) => b.name);
  for (const r of rules) {
    const match = names.map((n) => (r.bones ? (r.bones instanceof RegExp ? r.bones.test(n) : r.bones.includes(n)) : true));
    for (let i = 0; i < data.nV; i++) {
      if (Math.round(data.tint[i * 4 + 3]) !== 0) continue;
      let w = 0;
      for (let k = 0; k < 4; k++) if (match[data.skinIndex[i * 4 + k]]) w += data.skinWeight[i * 4 + k];
      if (r.region) w *= r.region(data.pos[i * 3], data.pos[i * 3 + 1], data.pos[i * 3 + 2]);
      w = Math.min(1, Math.max(0, w)) * (r.amount ?? 1);
      if (w <= 0) continue;
      for (const arr of [data.tint, data.pat]) {
        for (let c = 0; c < 3; c++) {
          const v = arr[i * 4 + c];
          const to = r.set ? r.set[c] : v * r.mul[c];
          arr[i * 4 + c] = v + (to - v) * w;
        }
      }
    }
  }
}

function meshArrays(data, skel, scale) {
  const n = data.nV;
  const pos = new Float32Array(n * 3), nrm = new Float32Array(n * 3), tan = new Float32Array(n * 4);
  const col = new Float32Array(n * 4), uv = new Float32Array(n * 2), uv2 = new Float32Array(n * 2);
  const c0 = new Float32Array(n * 4), c1 = new Float32Array(n * 4);
  // rest frame for the shader's hair, scale and feather detail (it must stick to the skin as it
  // moves): position (library metres), comb and normal (octahedral, split over the w channels)
  const c2 = new Float32Array(n * 4), c3 = new Float32Array(n * 4);
  const joints = new Uint16Array(n * 4), weights = new Float32Array(n * 4);
  const sink = Number.isFinite(data.seamSink) ? data.seamSink : 0;
  const seamEnd = 0.1;
  for (let i = 0; i < n; i++) {
    const nx = data.nrm[i * 3], ny = data.nrm[i * 3 + 1], nz = data.nrm[i * 3 + 2];
    const fade = data.coat[i * 4 + 3];
    // (the library sinks the handed-over half of an overlap band under the other surface)
    const st = Math.min(1, Math.max(0, (0.5 - fade) / (0.5 - seamEnd)));
    const d = sink * st * st;
    const x = data.pos[i * 3] - nx * d, y = data.pos[i * 3 + 1] - ny * d, z = data.pos[i * 3 + 2] - nz * d;
    pos[i * 3] = -x * scale; pos[i * 3 + 1] = y * scale; pos[i * 3 + 2] = -z * scale;
    nrm[i * 3] = -nx; nrm[i * 3 + 1] = ny; nrm[i * 3 + 2] = -nz;
    // comb, made tangent to the surface
    let cx = data.comb[i * 3], cy = data.comb[i * 3 + 1], cz = data.comb[i * 3 + 2];
    const dn = cx * nx + cy * ny + cz * nz;
    cx -= nx * dn; cy -= ny * dn; cz -= nz * dn;
    let cl = Math.hypot(cx, cy, cz);
    if (cl < 1e-6) {
      // any tangent will do where there is no flow
      cx = ny; cy = -nx; cz = 0; cl = Math.hypot(cx, cy, cz);
      if (cl < 1e-6) { cx = 0; cy = nz; cz = -ny; cl = Math.hypot(cx, cy, cz) || 1; }
    }
    tan[i * 4] = -cx / cl; tan[i * 4 + 1] = cy / cl; tan[i * 4 + 2] = -cz / cl; tan[i * 4 + 3] = 1;
    const [ox, oy] = octEncode(-nx, ny, -nz);
    c2[i * 4] = -data.pos[i * 3]; c2[i * 4 + 1] = data.pos[i * 3 + 1]; c2[i * 4 + 2] = -data.pos[i * 3 + 2]; c2[i * 4 + 3] = ox;
    c3[i * 4] = -cx / cl; c3[i * 4 + 1] = cy / cl; c3[i * 4 + 2] = -cz / cl; c3[i * 4 + 3] = oy;
    col[i * 4] = data.tint[i * 4]; col[i * 4 + 1] = data.tint[i * 4 + 1]; col[i * 4 + 2] = data.tint[i * 4 + 2];
    col[i * 4 + 3] = Math.max(0, Math.min(1, data.pat[i * 4 + 3]));
    uv[i * 2] = data.coat[i * 4]; uv[i * 2 + 1] = data.coat[i * 4 + 1];
    uv2[i * 2] = data.coat[i * 4 + 2] * scale; uv2[i * 2 + 1] = data.tint[i * 4 + 3];
    c0[i * 4] = data.pat[i * 4]; c0[i * 4 + 1] = data.pat[i * 4 + 1]; c0[i * 4 + 2] = data.pat[i * 4 + 2]; c0[i * 4 + 3] = fade;
    for (let k = 0; k < 4; k++) c1[i * 4 + k] = data.surf[i * 4 + k];
    let wsum = 0;
    for (let k = 0; k < 4; k++) wsum += data.skinWeight[i * 4 + k];
    for (let k = 0; k < 4; k++) {
      const w = data.skinWeight[i * 4 + k] / (wsum || 1);
      joints[i * 4 + k] = w > 0 ? skel.skinBone[data.skinIndex[i * 4 + k]] : 0;
      weights[i * 4 + k] = w;
    }
  }
  // triangles wholly inside the handed-over part of an overlap band are never seen
  const tris = [];
  for (let t = 0; t < data.index.length; t += 3) {
    const a = data.index[t], b = data.index[t + 1], c = data.index[t + 2];
    if (data.coat[a * 4 + 3] < seamEnd && data.coat[b * 4 + 3] < seamEnd && data.coat[c * 4 + 3] < seamEnd) continue;
    // the half turn keeps the winding (a rotation), so the faces stay front-facing
    tris.push(a, b, c);
  }
  const index = n < 65536 ? new Uint16Array(tris) : new Uint32Array(tris);
  return { pos, nrm, tan, col, uv, uv2, c0, c1, c2, c3, joints, weights, index };
}

/** Octahedral encoding of a unit vector into [-1, 1]^2. */
function octEncode(x, y, z) {
  const l = Math.abs(x) + Math.abs(y) + Math.abs(z) || 1;
  let u = x / l, v = y / l;
  if (z < 0) { const pu = u; u = (1 - Math.abs(v)) * Math.sign(pu || 1); v = (1 - Math.abs(pu)) * Math.sign(v || 1); }
  return [u, v];
}

/** Eyeball spheres, rigid on their bone, with eye-space coordinates for the eye shader. */
function eyeArrays(data, skel, scale) {
  const eyes = data.eyes || [];
  if (!eyes.length) return null;
  const SEG = 20, RINGS = 14;
  const pos = [], nrm = [], col = [], uv = [], uv2 = [], c0 = [], joints = [], weights = [], index = [];
  const boneIndex = Object.fromEntries(data.bones.map((b, i) => [b.name, i]));
  const pupilType = { round: 0, slit: 1, bar: 2 };
  for (const ed of eyes) {
    const E = ed.spec, r = E.r * (ed.scale || 1);
    const ex = new THREE.Vector3(...ed.x), ey = new THREE.Vector3(...ed.y), ez = new THREE.Vector3(...ed.z);
    const c = new THREE.Vector3(...ed.c);
    const look = ed.look || {};
    const iris = look.iris || { mid: [0.4, 0.25, 0.08] };
    const sclera = (look.sclera && look.sclera.color) || [0.2, 0.15, 0.1];
    const ps = look.pupilSize || [0.3, 0.5];
    const pupil = 0.5 * (ps[0] + ps[1]);
    const bone = skel.skinBone[boneIndex[ed.bone || 'head'] ?? boneIndex.head];
    const base = pos.length / 3;
    for (let j = 0; j <= RINGS; j++) {
      const th = (Math.PI * j) / RINGS; // 0 at the front pole
      for (let i = 0; i <= SEG; i++) {
        const ph = (2 * Math.PI * i) / SEG;
        const lx = Math.sin(th) * Math.cos(ph), ly = Math.sin(th) * Math.sin(ph), lz = Math.cos(th);
        const nv = new THREE.Vector3().addScaledVector(ex, lx).addScaledVector(ey, ly).addScaledVector(ez, lz).normalize();
        const p = c.clone().addScaledVector(nv, r);
        pos.push(-p.x * scale, p.y * scale, -p.z * scale);
        nrm.push(-nv.x, nv.y, -nv.z);
        col.push(iris.mid[0], iris.mid[1], iris.mid[2], 1);
        uv.push(lx, ly);
        uv2.push(lz, pupilType[look.pupil] ?? 0);
        c0.push(sclera[0], sclera[1], sclera[2], pupil);
        joints.push(bone, 0, 0, 0);
        weights.push(1, 0, 0, 0);
      }
    }
    for (let j = 0; j < RINGS; j++) {
      for (let i = 0; i < SEG; i++) {
        const a = base + j * (SEG + 1) + i, b = a + SEG + 1;
        index.push(a, b, a + 1, a + 1, b, b + 1);
      }
    }
  }
  const nV = pos.length / 3;
  return {
    pos: new Float32Array(pos), nrm: new Float32Array(nrm), col: new Float32Array(col), uv: new Float32Array(uv),
    uv2: new Float32Array(uv2), c0: new Float32Array(c0), joints: new Uint16Array(joints), weights: new Float32Array(weights),
    index: nV < 65536 ? new Uint16Array(index) : new Uint32Array(index),
  };
}

/**
 * Writes the .glb. clips: [{ name, frames, dt, loop }] recorded by recorder.mjs. Returns
 * { bytes, skel, stats }.
 */
export function writeAnimalGlb({ name, data, skeleton, clips, scale, forceLeaf = [], recolor: rules = null }) {
  const skel = exportSkeleton(data, skeleton, clips, scale, forceLeaf);
  recolor(data, rules);
  const g = new GlbWriter('ashfall-basin animal_bake (procedural-animals)');
  // bones as nodes
  const firstBone = g.json.nodes.length;
  const restLocal = skel.bones.map((b, k) => {
    if (b.parent < 0) return skel.bind[k].clone();
    return new THREE.Matrix4().multiplyMatrices(skel.bind[b.parent].clone().invert(), skel.bind[k]);
  });
  skel.bones.forEach((b, k) => {
    const t = new THREE.Vector3(), r = new THREE.Quaternion(), s = new THREE.Vector3();
    restLocal[k].decompose(t, r, s);
    g.node({ name: b.name, translation: t.toArray(), rotation: r.normalize().toArray() });
  });
  skel.bones.forEach((b, k) => {
    const kids = skel.bones.map((c, i) => (c.parent === k ? firstBone + i : -1)).filter((i) => i >= 0);
    if (kids.length) g.json.nodes[firstBone + k].children = kids;
  });
  const ibm = new Float32Array(skel.bones.length * 16);
  skel.bind.forEach((m, k) => m.clone().invert().toArray(ibm, k * 16));
  const skin = g.skin({ joints: skel.bones.map((_, k) => firstBone + k), skeleton: firstBone, inverseBindMatrices: g.accessor(ibm, 'MAT4') });

  const coatMat = g.material({ name: 'coat', pbrMetallicRoughness: { baseColorFactor: [1, 1, 1, 1], metallicFactor: 0, roughnessFactor: 0.9 } });
  const eyeMat = g.material({ name: 'eye', pbrMetallicRoughness: { baseColorFactor: [0.1, 0.07, 0.04, 1], metallicFactor: 0, roughnessFactor: 0.15 } });
  const primitives = [];
  const M = meshArrays(data, skel, scale);
  primitives.push({
    attributes: {
      POSITION: g.vertexAttribute(M.pos, 'VEC3', true), NORMAL: g.vertexAttribute(M.nrm, 'VEC3'),
      TANGENT: g.vertexAttribute(M.tan, 'VEC4'), COLOR_0: g.vertexAttribute(M.col, 'VEC4'),
      TEXCOORD_0: g.vertexAttribute(M.uv, 'VEC2'), TEXCOORD_1: g.vertexAttribute(M.uv2, 'VEC2'),
      _CUSTOM0: g.vertexAttribute(M.c0, 'VEC4'), _CUSTOM1: g.vertexAttribute(M.c1, 'VEC4'),
      _CUSTOM2: g.vertexAttribute(M.c2, 'VEC4'), _CUSTOM3: g.vertexAttribute(M.c3, 'VEC4'),
      JOINTS_0: g.vertexAttribute(M.joints, 'VEC4'), WEIGHTS_0: g.vertexAttribute(M.weights, 'VEC4'),
    },
    indices: g.indices(M.index), material: coatMat, mode: 4,
  });
  const E = eyeArrays(data, skel, scale);
  if (E) {
    primitives.push({
      attributes: {
        POSITION: g.vertexAttribute(E.pos, 'VEC3', true), NORMAL: g.vertexAttribute(E.nrm, 'VEC3'),
        COLOR_0: g.vertexAttribute(E.col, 'VEC4'), TEXCOORD_0: g.vertexAttribute(E.uv, 'VEC2'),
        TEXCOORD_1: g.vertexAttribute(E.uv2, 'VEC2'), _CUSTOM0: g.vertexAttribute(E.c0, 'VEC4'),
        JOINTS_0: g.vertexAttribute(E.joints, 'VEC4'), WEIGHTS_0: g.vertexAttribute(E.weights, 'VEC4'),
      },
      indices: g.indices(E.index), material: eyeMat, mode: 4,
    });
  }
  const mesh = g.mesh({ name: name + '_mesh', primitives });
  const meshNode = g.node({ name: 'Body', mesh, skin });
  g.json.scenes[0].nodes.push(firstBone, meshNode);

  // animations
  for (const clip of clips) {
    const tracks = clip.frames.map((f) => frameLocals(f, skel, scale));
    if (clip.loop) closeLoop(tracks);
    // quaternion sign continuity (no long-way interpolation between keys)
    for (let i = 1; i < tracks.length; i++) {
      for (let k = 0; k < skel.bones.length; k++) if (tracks[i][k].r.dot(tracks[i - 1][k].r) < 0) {
        const q = tracks[i][k].r; q.set(-q.x, -q.y, -q.z, -q.w);
      }
    }
    const times = new Float32Array(tracks.length);
    for (let i = 0; i < tracks.length; i++) times[i] = i * clip.dt;
    const input = g.accessor(times, 'SCALAR', { minMax: true });
    const channels = [], samplers = [];
    for (let k = 1; k < skel.bones.length; k++) {
      const b = skel.bones[k];
      const add = (path, arr, type) => {
        samplers.push({ input, output: g.accessor(arr, type), interpolation: 'LINEAR' });
        channels.push({ sampler: samplers.length - 1, target: { node: firstBone + k, path } });
      };
      if (b.leaf) {
        const s = new Float32Array(tracks.length * 3);
        tracks.forEach((f, i) => f[k].s.toArray(s, i * 3));
        add('scale', s, 'VEC3');
        continue;
      }
      const t = new Float32Array(tracks.length * 3), r = new Float32Array(tracks.length * 4);
      tracks.forEach((f, i) => { f[k].t.toArray(t, i * 3); f[k].r.toArray(r, i * 4); });
      add('translation', t, 'VEC3');
      add('rotation', r, 'VEC4');
    }
    g.animation({ name: clip.loop ? clip.name + '-loop' : clip.name, channels, samplers });
  }
  const bytes = g.toBytes();
  return { bytes, skel, stats: { vertices: M.pos.length / 3 + (E ? E.pos.length / 3 : 0), triangles: M.index.length / 3, bones: skel.bones.length } };
}
