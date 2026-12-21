// Our game's postures, made with the library's own quadruped engine: a pose is a function that
// blends the engine's posture parameters P (see the library's core/motion/actions.js) every frame,
// layered after the species' behaviour hook. The engine's IK, balance, springs and secondary
// motion still do the work, so the poses move like the library's built-in actions.
//
// Units: lengths in P (headRaise, neckReach, fwd) are engine units (x cfg.k); divide species metres
// by cfg.unit. dropF / dropH are fractions of the girdle height; angles in radians; headPitch > 0
// lowers the nose; earFlat 1 pins the ears back; tailLift > 0 raises the tail.

const clamp = (x, a, b) => Math.min(b, Math.max(a, x));
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
const mx = (P, k, v, w) => { P[k] += (v - P[k]) * w; };
const mxLeg = (P, i, k, v, w) => { const l = P.legs[i]; l[k] += (v - l[k]) * w; };

/** The species with our pose layer added to its behaviour hook (quadrupeds only). */
export function withPoseHook(species) {
  if (species.plan !== 'quadruped') return species;
  const hooks = species.motion?.hooks || {};
  const update = (P, dt, L) => {
    if (hooks.update) hooks.update(P, dt, L);
    const e = L.engine;
    if (e._ashPose) {
      e._ashPoseT = (e._ashPoseT || 0) + dt;
      e._ashPose(P, e._ashPoseT, e, L, dt);
    }
  };
  return { ...species, motion: { ...species.motion, hooks: { ...hooks, update } } };
}

/** Starts a pose (null stops it). */
export function setPose(animal, fn) {
  const e = animal.motion;
  e._ashPose = fn;
  e._ashPoseT = 0;
}

const ramp = (t, k = 0.6) => smooth(0, k, t);

/** A forefoot lifted and slammed down on its own spot, every `period` s from `start`. */
function forefootStomp(P, e, t, w, leg, period, start, height) {
  const ph = t - start;
  if (ph < 0) return;
  const u = (ph % period) / period;
  const lift = smooth(0.0, 0.35, u) * (1 - smooth(0.42, 0.5, u));
  const L = e.legs[leg];
  const s = e.cfg.s;
  const tp = L.plant.clone();
  tp.y += height * s * lift;
  const f = e.forward(e.heading, tp.clone().set(0, 0, 0));
  tp.addScaledVector(f, 0.03 * s * lift);
  P.legs[leg].target.copy(tp);
  mxLeg(P, leg, 'reach', 1, w);
  mx(P, 'dropF', 0.05 + 0.04 * (1 - lift), w);
}

// ------------------------------------------------------------------------------------------------
// Pose library. Each takes (P, t, e) with t the pose's own time.

export const POSES = {
  // stands tall, head up, ears forward, tail a little up: watching something
  alert(P, t, e) {
    const w = ramp(t, 0.5), u = 1 / e.cfg.unit;
    mx(P, 'headRaise', 0.06 * u, w); mx(P, 'headPitch', -0.1, w);
    mx(P, 'earFlat', -0.25, w); mx(P, 'earTwitch', 0.2, w);
    mx(P, 'tailLift', 0.15, w);
  },
  // the run of an animal charging: head low and forward, ears pinned, tail up
  charge(P, t, e) {
    const w = ramp(t, 0.4), u = 1 / e.cfg.unit;
    mx(P, 'headRaise', -0.05 * u, w); mx(P, 'headPitch', 0.22, w);
    mx(P, 'earFlat', 1, w); mx(P, 'earTwitch', 0, w);
    mx(P, 'tailLift', 0.35, w);
    P.furRaise = Math.max(P.furRaise || 0, w);
  },
  // hoofed animals charge with the head down, antlers or horns forward
  chargeHorns(P, t, e) {
    const w = ramp(t, 0.4), u = 1 / e.cfg.unit;
    mx(P, 'headRaise', -0.12 * u, w); mx(P, 'headPitch', 0.6, w);
    mx(P, 'earFlat', 1, w); mx(P, 'earTwitch', 0, w);
  },
  // running away: ears back, tail down (predators) or up (hoofed: the deer engine flags it)
  flee(P, t, e) {
    const w = ramp(t, 0.4);
    mx(P, 'earFlat', 0.6, w); mx(P, 'earTwitch', 0, w);
  },
  fleeTucked(P, t, e) {
    const w = ramp(t, 0.4);
    mx(P, 'earFlat', 0.8, w); mx(P, 'earTwitch', 0, w);
    mx(P, 'tailLift', -0.6, w); mx(P, 'tailStiff', 1.4, w);
  },
  // a cat's stalking crouch: low body, head low and level with the back, ears forward, tail low
  crouch(P, t, e) {
    const w = ramp(t, 0.6), u = 1 / e.cfg.unit;
    mx(P, 'dropF', 0.34, w); mx(P, 'dropH', 0.3, w);
    mx(P, 'headRaise', -0.07 * u, w); mx(P, 'headPitch', 0.15, w);
    mx(P, 'earFlat', -0.1, w); mx(P, 'tailLift', -0.25, w);
    mx(P, 'tailIdle', 0.6, w);
  },
  // a threatened cat: crouched, ears flat, mouth wide open and trembling, head raised at the threat
  hiss(P, t, e) {
    const w = ramp(t, 0.35), u = 1 / e.cfg.unit;
    mx(P, 'dropF', 0.22, w); mx(P, 'dropH', 0.12, w);
    mx(P, 'headRaise', 0.02 * u, w); mx(P, 'headPitch', -0.18, w);
    mx(P, 'earFlat', 1.1, w); mx(P, 'earTwitch', 0, w);
    P.jaw = Math.max(P.jaw, w * (0.5 + 0.06 * Math.sin(t * 31)) * smooth(0.15, 0.4, t)); mx(P, 'jawOmega', 40, w);
    mx(P, 'tailLift', 0.2, w);
    P.furRaise = Math.max(P.furRaise || 0, w);
  },
  // bear, stressed: head low, ears pinned, loud huffs with the jaw popping, a forepaw slapping the
  // ground every few seconds, the body lurching forward with it
  huff(P, t, e) {
    const w = ramp(t, 0.5), u = 1 / e.cfg.unit;
    mx(P, 'headRaise', -0.07 * u, w); mx(P, 'headPitch', 0.2, w);
    mx(P, 'earFlat', 1, w); mx(P, 'earTwitch', 0, w);
    // huffs: the jaw pops open and shut, the chest heaves
    const ph = t % 1.7;
    const pop = smooth(0.0, 0.06, ph) * (1 - smooth(0.12, 0.2, ph));
    P.jaw = Math.max(P.jaw, 0.42 * pop * w); mx(P, 'jawOmega', 45, w);
    mx(P, 'breathAmp', 2.5, w); mx(P, 'breathRate', 3, w);
    // the slap: lift, slam, lurch
    const s = (t - 0.8) % 3.4;
    if (t > 0.8) {
      const lunge = smooth(0.45, 0.6, s) * (1 - smooth(0.75, 1.2, s));
      mx(P, 'fwd', 0.08 * u, w * lunge); mx(P, 'dropF', 0.12, w * lunge);
      const lift = smooth(0.0, 0.4, s) * (1 - smooth(0.5, 0.6, s));
      const L = e.legs[1], sc = e.cfg.s;
      const tp = L.plant.clone();
      const f = e.forward(e.heading, tp.clone().set(0, 0, 0));
      tp.addScaledVector(f, 0.12 * sc * smooth(0.0, 0.6, s));
      tp.y += 0.28 * sc * lift;
      P.legs[1].target.copy(tp);
      mxLeg(P, 1, 'reach', 1, w * smooth(0, 0.2, s) * (1 - smooth(1.0, 1.4, s)));
    }
    P.furRaise = Math.max(P.furRaise || 0, w);
  },
  // hoofed threat: head lowered, horns or antlers forward and swinging, ears back, a forefoot
  // stamping now and then
  lowered(P, t, e) {
    const w = ramp(t, 0.5), u = 1 / e.cfg.unit;
    mx(P, 'headRaise', -0.13 * u, w); mx(P, 'headPitch', 0.6, w);
    mx(P, 'headYaw', Math.sin(t * 2.6) * 0.28, w);
    mx(P, 'earFlat', 1, w); mx(P, 'earTwitch', 0, w);
    mx(P, 'dropF', 0.06, w);
    forefootStomp(P, e, t, w, 1, 2.2, 1.0, 0.12);
    P.furRaise = Math.max(P.furRaise || 0, w);
  },
  // hoofed, suspicious or irritated: head up at the threat, a forefoot stamped hard over and over
  stomp(P, t, e) {
    const w = ramp(t, 0.4), u = 1 / e.cfg.unit;
    mx(P, 'gaitW', 0, w); mx(P, 'legGait', 0, w);
    mx(P, 'headRaise', 0.03 * u, w); mx(P, 'headPitch', 0.05, w);
    mx(P, 'earFlat', 0.5, w); mx(P, 'earTwitch', 0.2, w);
    forefootStomp(P, e, t, w, 0, 1.0, 0.35, 0.16);
    P.furRaise = Math.max(P.furRaise || 0, w);
  },
  // a bull elk's bugle: neck stretched, nose up, mouth open, ears back
  bugle(P, t, e) {
    const w = ramp(t, 0.6), u = 1 / e.cfg.unit;
    mx(P, 'headRaise', 0.05 * u, w); mx(P, 'neckReach', 0.06 * u, w);
    mx(P, 'headPitch', -0.75, w);
    mx(P, 'earFlat', 0.6, w); mx(P, 'earTwitch', 0, w);
    P.jaw = Math.max(P.jaw, w * smooth(0.4, 0.9, t) * (0.32 + 0.05 * Math.sin(t * 7)));
    mx(P, 'breathAmp', 2, w);
    mx(P, 'tailLift', 0.2, w);
  },
  // the wolf's howl while sitting (the library's standing howl, see wolf behaviour)
  howl(P, t, e) {
    const w = ramp(t, 0.9), u = 1 / e.cfg.unit;
    mx(P, 'lookW', 0, w);
    mx(P, 'headRaise', 0.07 * u, w); mx(P, 'neckReach', -0.03 * u, w);
    mx(P, 'headPitch', -1.0, w);
    const o = smooth(0.5, 1.2, t);
    P.jaw = Math.max(P.jaw, (0.2 + 0.03 * Math.sin(t * 5.1)) * o * w); mx(P, 'jawOmega', 6, w);
    mx(P, 'earFlat', 0.55, w); mx(P, 'earTwitch', 0, w);
    mx(P, 'breathAmp', 0.4, w); mx(P, 'eyelid', 0.45, o * w);
  },
  // a bear at a door or a tree: standing up, forepaws raking high in front of the chest
  scratch(P, t, e) {
    const w = smooth(1.2, 1.8, t);
    if (w <= 0) return;
    const s = e.cfg.s, f = e.forward(e.heading, P.headPos.clone().set(0, 0, 0)), l = e.left(e.heading, P.headPos.clone().set(0, 0, 0));
    for (let i = 0; i < 2; i++) {
      const L = e.legs[i];
      const ph = (t * 1.6 + (i === 0 ? 0 : 0.5)) % 1;
      const tp = e.fr.shC.clone().addScaledVector(f, 0.34 * s).addScaledVector(l, L.def.s * 0.16 * s);
      tp.y += (0.12 + 0.22 * Math.sin(ph * Math.PI * 2)) * s;
      P.legs[i].target.lerp(tp, w / Math.max(1e-3, P.legs[i].reach + w));
      mxLeg(P, i, 'reach', 1, w);
    }
    mx(P, 'headPitch', 0.25, w);
    P.jaw = Math.max(P.jaw, 0.12 * w * (t % 2.2 < 0.3 ? 1 : 0));
  },
  // grazing: nose to the ground (the library's eat), with no head-up checks
  quietGraze(P, t, e) {
    if (e._deer && e._deer.graze) e._deer.graze.checkIn = 1e9;
  },
};
