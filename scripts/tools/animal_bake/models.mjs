// The game's models and how each is made from the library: species, coat (variant), sex, seed,
// quality tier, the uniform scale that sizes it for the game (the old procedural model's size;
// see AnimalModels.params), the gait speeds of its locomotion loops (library m/s, before the
// scale), styled loops and postures (clips.mjs, poses.mjs).
//
// loco      { clip: speed }        locomotion loops; the engine picks its gait from the speed
//                                  (forceGait { clip: gait } to pin one)
// styles    { pose: { pose, gaits } }  the same loops run in a posture (charging, fleeing, crouched);
//                                  'idle' in gaits records the posture standing
// poses     { pose: { action, opts, pose, in, loop, out, once, from } }  posture clips: an entry
//                                  (in s), a held loop (loop s) and an exit (out s), or one clip
//                                  (once s); action = a library action, pose = one of poses.mjs
// overrides params over the seeded individual
// fit       false: the game uses the baked size as it is (it is not fitted to the old model)

// Wolves (wolf.gd): alert, lie, sit, howl (seated), flee, and the charge.
const WOLF = {
  species: 'wolf', sex: 'male', quality: 'medium', scale: 1.0,
  loco: { walk: 1.15, trot: 2.6, canter: 5.0, gallop: 9.0 },
  styles: {
    charge: { pose: 'charge', gaits: ['idle', 'gallop'] },
    flee: { pose: 'fleeTucked', gaits: ['trot', 'gallop'] },
  },
  poses: {
    alert: { pose: 'alert', in: 0.6, loop: 3 },
    lie: { action: 'lie', opts: { side: 1 }, in: 2.0, loop: 3, out: 1.6 },
    sit: { action: 'sit', in: 1.6, loop: 3, out: 1.4 },
    howl: { from: { action: 'sit', settle: 2.2 }, pose: 'howl', in: 1.4, loop: 3.4, out: 1.2, outToFrom: true },
  },
};

// Bears (bear.gd, black_bear.gd): feeding and sniffing, standing up to look, the stressed huff
// (jaw pops, a forepaw slapping the ground), bluff charges, the swat, fleeing; black bears also
// scratch at doors standing up.
const BEAR = {
  species: 'bear', quality: 'medium',
  loco: { walk: 1.2, amble: 2.4, canter: 4.0, gallop: 8.0 },
  styles: {
    charge: { pose: 'charge', gaits: ['idle', 'canter', 'gallop'] },
    flee: { pose: 'fleeTucked', gaits: ['amble', 'gallop'] },
  },
  poses: {
    alert: { pose: 'alert', in: 0.6, loop: 3 },
    feed: { action: 'eat', opts: { duration: 1e9 }, in: 1.2, loop: 4, out: 1.0 },
    sniff: { action: 'sniff', opts: { duration: 1e6 }, in: 0.8, loop: 4.4, out: 0.8 },
    rear: { action: 'standup', opts: { duration: 1e6 }, in: 1.6, loop: 4.4, out: 1.4 },
    huff: { pose: 'huff', in: 0.5, loop: 3.4 },
    lowered: { pose: 'lowered', in: 0.5, loop: 4.4 },
    swipe: { action: 'attack', once: 2.2 },
  },
};

// Elk, mule deer (grazer.gd, elk.gd, mule_deer.gd): graze, alert, stomp, flee with the tail up,
// lowered head and charge.
const DEER = {
  species: 'deer', quality: 'medium',
  loco: { walk: 1.1, trot: 2.9, gallop: 7.0 },
  styles: {
    flee: { pose: 'flee', gaits: ['trot', 'gallop'] },
    charge: { pose: 'chargeHorns', gaits: ['idle', 'trot', 'gallop'] },
  },
  poses: {
    alert: { action: 'alert', opts: { duration: 1e9 }, in: 0.8, loop: 3 },
    graze: { action: 'eat', opts: { duration: 1e9 }, pose: 'quietGraze', in: 1.4, loop: 4, out: 1.0 },
    stomp: { pose: 'stomp', in: 0.4, loop: 2.0 },
    lowered: { pose: 'lowered', in: 0.5, loop: 4.4 },
  },
};

const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };

// Elk colouring over the deer's coat: a dark chestnut neck, head and legs, a buff body, and the
// big pale rump patch round a short tail (no white flag).
const ELK_COLORS = [
  { mul: [1.02, 0.9, 0.72] },
  { bones: /^(neck|head|jaw|ear)/, mul: [0.42, 0.33, 0.27] },
  { bones: /^(radius|metacarpus|tibia|metatarsus|fpaw|hpaw)/, mul: [0.45, 0.36, 0.3] },
  { region: (x, y, z) => smooth(-0.5, -0.62, z) * smooth(0.45, 0.6, y), set: [0.62, 0.46, 0.25] },
  { bones: /^tail/, set: [0.62, 0.46, 0.25] },
];

export const MODELS = {
  wolf_grey: { ...WOLF, variant: 'grey', seed: 3 },
  wolf_black: { ...WOLF, variant: 'black', seed: 5 },
  wolf_pale: { ...WOLF, variant: 'pale', seed: 2, sex: 'female' },

  grizzly: { ...BEAR, variant: 'grizzly', sex: 'male', seed: 2, scale: 1.25, overrides: { bleach: 0.12, coatLightness: -0.12, coatWarmth: 0.45 }, recolor: [{ mul: [1.08, 0.88, 0.66] }] },
  black_bear: {
    ...BEAR, variant: 'black', sex: 'male', seed: 4, scale: 1.08,
    poses: { ...BEAR.poses, scratch: { action: 'standup', opts: { duration: 1e6 }, pose: 'scratch', in: 1.8, loop: 4.4, out: 1.4 } },
  },

  // the cougar: a lioness without the mane and leg spots, paler and greyer; it stalks crouched,
  // hisses, lies up and pounces
  cougar: {
    species: 'lion', variant: 'tawny', sex: 'female', seed: 3, quality: 'medium', scale: 0.78,
    overrides: { mane: 0, maneDark: 0, legSpots: 0, belly: 0.4, coatLightness: -0.25, coatWarmth: 0.35 },
    recolor: [{ mul: [0.86, 0.74, 0.62] }],
    loco: { walk: 1.2, trot: 2.9, gallop: 7.0, sprint: 12.0 },
    styles: {
      crouch: { pose: 'crouch', gaits: ['idle', 'walk', 'trot'] },
      charge: { pose: 'charge', gaits: ['idle', 'gallop', 'sprint'] },
      flee: { pose: 'fleeTucked', gaits: ['trot', 'gallop'] },
    },
    poses: {
      alert: { pose: 'alert', in: 0.6, loop: 3 },
      hiss: { pose: 'hiss', in: 0.5, loop: 2.0 },
      lie: { action: 'lie', opts: { side: 1 }, in: 2.0, loop: 3, out: 1.6 },
      pounce: { action: 'attack', once: 1.0, fromRun: 8.0 },
    },
  },

  // elk: a big deer in the red-brown summer coat; the bull carries a mature rack (hard, no velvet)
  elk_cow: { ...DEER, variant: 'summer', sex: 'female', seed: 7, scale: 1.45, recolor: ELK_COLORS },
  elk_bull: {
    ...DEER, variant: 'summer', sex: 'male', age: 'adult', seed: 17, scale: 1.5, recolor: ELK_COLORS,
    poses: { ...DEER.poses, bugle: { pose: 'bugle', in: 1.0, loop: 3.0, out: 0.8 } },
  },
  // the mule deer doe: winter grey-brown, stots (bound) when it flees
  mule_deer: {
    ...DEER, variant: 'winter', sex: 'female', seed: 11, scale: 1.0,
    loco: { ...DEER.loco, bound: 11.0 },
    forceGait: { bound: 'bound' },
  },

  // the mountain goat: a white, shaggy, bearded goat with short black horns
  mountain_goat: {
    species: 'goat', variant: 'saanen', sex: 'male', seed: 5, quality: 'medium', scale: 1.0,
    overrides: {
      shaggy: 1, beard: 0.2, mane: 1, heavy: 1, udder: 0, wattles: false, roman: 0, hornColor: 0x1e1b18,
      horns: { len: 0.2, base: 0.02, curve: 0.6, spread: 0.05, upright: 0.35 },
    },
    loco: { walk: 0.9, trot: 2.4, gallop: 5.0 },
    styles: {
      flee: { pose: 'flee', gaits: ['trot', 'gallop'] },
      charge: { pose: 'chargeHorns', gaits: ['idle', 'trot', 'gallop'] },
    },
    poses: {
      alert: { pose: 'alert', in: 0.6, loop: 3 },
      graze: { action: 'eat', opts: { duration: 1e9 }, in: 1.4, loop: 4, out: 1.0 },
      stomp: { pose: 'stomp', in: 0.4, loop: 2.0 },
      lowered: { pose: 'lowered', in: 0.5, loop: 4.4 },
    },
  },

  // the raven: a large, all-black crow
  raven: { species: 'crow', plan: 'bird', variant: 'american', seed: 1, quality: 'low', scale: 1.35, fit: false },

  // the rattlesnake: the western diamondback, coiled
  rattlesnake: { species: 'snake', plan: 'snake', variant: 'rattlesnake', seed: 1, quality: 'medium', scale: 0.85, fit: false },
};
