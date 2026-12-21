// A small glTF 2.0 binary (.glb) writer: one buffer, nodes, skinned meshes, materials and
// animations. Enough for skinned animals; three's GLTFExporter needs browser APIs (Blob,
// FileReader) that Node does not have.

const FLOAT = 5126;
const UBYTE = 5121;
const USHORT = 5123;
const UINT = 5125;
const ARRAY_BUFFER = 34962;
const ELEMENT_ARRAY_BUFFER = 34963;
const COMPONENTS = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT4: 16 };

export class GlbWriter {
  constructor(generator) {
    this.json = {
      asset: { version: '2.0', generator },
      scene: 0,
      scenes: [{ nodes: [] }],
      nodes: [],
      meshes: [],
      materials: [],
      skins: [],
      animations: [],
      accessors: [],
      bufferViews: [],
      buffers: [{ byteLength: 0 }],
    };
    this.chunks = [];
    this.byteLength = 0;
  }

  /** Appends a typed array as a buffer view; returns its index. */
  view(array, target) {
    const pad = (4 - (this.byteLength % 4)) % 4;
    if (pad) { this.chunks.push(new Uint8Array(pad)); this.byteLength += pad; }
    const bytes = new Uint8Array(array.buffer, array.byteOffset, array.byteLength);
    const view = { buffer: 0, byteOffset: this.byteLength, byteLength: bytes.byteLength };
    if (target) view.target = target;
    this.chunks.push(bytes.slice());
    this.byteLength += bytes.byteLength;
    this.json.bufferViews.push(view);
    return this.json.bufferViews.length - 1;
  }

  /** Adds an accessor for `array` of `type` (SCALAR, VEC2, ...); returns its index. */
  accessor(array, type, { target, minMax = false, normalized = false } = {}) {
    const componentType = array instanceof Float32Array ? FLOAT
      : array instanceof Uint32Array ? UINT
        : array instanceof Uint16Array ? USHORT
          : array instanceof Uint8Array ? UBYTE : null;
    if (componentType === null) throw new Error('unsupported array type');
    const n = COMPONENTS[type];
    const acc = { bufferView: this.view(array, target), componentType, count: array.length / n, type };
    if (normalized) acc.normalized = true;
    if (minMax) {
      const min = new Array(n).fill(Infinity), max = new Array(n).fill(-Infinity);
      for (let i = 0; i < array.length; i++) {
        const c = i % n;
        if (array[i] < min[c]) min[c] = array[i];
        if (array[i] > max[c]) max[c] = array[i];
      }
      acc.min = min; acc.max = max;
    }
    this.json.accessors.push(acc);
    return this.json.accessors.length - 1;
  }

  vertexAttribute(array, type, minMax = false) {
    return this.accessor(array, type, { target: ARRAY_BUFFER, minMax });
  }

  indices(array) {
    return this.accessor(array, 'SCALAR', { target: ELEMENT_ARRAY_BUFFER });
  }

  node(def) {
    this.json.nodes.push(def);
    return this.json.nodes.length - 1;
  }

  material(def) {
    this.json.materials.push(def);
    return this.json.materials.length - 1;
  }

  mesh(def) {
    this.json.meshes.push(def);
    return this.json.meshes.length - 1;
  }

  skin(def) {
    this.json.skins.push(def);
    return this.json.skins.length - 1;
  }

  animation(def) {
    this.json.animations.push(def);
    return this.json.animations.length - 1;
  }

  /** The finished .glb file as bytes. */
  toBytes() {
    const j = this.json;
    for (const key of ['meshes', 'materials', 'skins', 'animations']) if (!j[key].length) delete j[key];
    j.buffers[0].byteLength = this.byteLength;
    let jsonBytes = new TextEncoder().encode(JSON.stringify(j));
    const jsonPad = (4 - (jsonBytes.length % 4)) % 4;
    const binPad = (4 - (this.byteLength % 4)) % 4;
    const jsonLen = jsonBytes.length + jsonPad;
    const binLen = this.byteLength + binPad;
    const total = 12 + 8 + jsonLen + 8 + binLen;
    const out = new Uint8Array(total);
    const dv = new DataView(out.buffer);
    dv.setUint32(0, 0x46546c67, true); // "glTF"
    dv.setUint32(4, 2, true);
    dv.setUint32(8, total, true);
    dv.setUint32(12, jsonLen, true);
    dv.setUint32(16, 0x4e4f534a, true); // "JSON"
    out.set(jsonBytes, 20);
    for (let i = 0; i < jsonPad; i++) out[20 + jsonBytes.length + i] = 0x20;
    let o = 20 + jsonLen;
    dv.setUint32(o, binLen, true);
    dv.setUint32(o + 4, 0x004e4942, true); // "BIN\0"
    o += 8;
    for (const c of this.chunks) { out.set(c, o); o += c.byteLength; }
    return out;
  }
}
