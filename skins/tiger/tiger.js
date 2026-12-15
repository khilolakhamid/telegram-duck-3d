// Ear wiggle for the "tiger" skin (three.js).
//
// tiger.glb has the same nodes as models/duck.glb, so the clips from duck.glb play on it unchanged.
// The skin adds two ears (Skin_Ear_Tilt_L / Skin_Ear_Tilt_R). While the duck is being petted
// (the "Pet" clip), this module makes the ears twitch and wiggle like a kitten's; when petting stops
// they ease back to their pose. The default animations are not changed.
//
// Usage:
//   import { enableTiger } from './skins/tiger/tiger.js';
//   const skin = await new GLTFLoader().loadAsync('skins/tiger/tiger.glb');
//   const tiger = enableTiger(skin.scene);
//   // in the render loop (after mixer.update):
//   tiger.update(dt, petAction ? petAction.getEffectiveWeight() : 0);   // 0..1 — how much "Pet" is playing

export function enableTiger(root) {
  const ears = [];
  for (const side of ['L', 'R']) {
    const t = root.getObjectByName('Skin_Ear_Tilt_' + side);
    if (!t) continue;
    const w = t.userData.wiggle || {};
    const b = w.base || [t.rotation.x, t.rotation.y, t.rotation.z];
    ears.push({ t, b, sg: w.side ?? (side === 'L' ? 1 : -1), amp: w.amp ?? 1, speed: w.speed ?? 1 });
  }
  const RAD = Math.PI / 180;
  let weight = 0, time = 0;
  return {
    update(dt, pet = 0) {
      dt = Math.min(dt || 0, 0.1);
      weight += (pet - weight) * Math.min(1, dt * 5);
      if (weight < 0.002 && !pet) {
        for (const E of ears) E.t.rotation.set(E.b[0], E.b[1], E.b[2]);
        return;
      }
      time += dt;
      for (const E of ears) {
        const tt = time * E.speed, ph = E.sg > 0 ? 0 : 1.9, A = weight * E.amp * RAD;
        const flick = Math.pow(Math.max(0, Math.sin(tt * 3.1 + ph)), 6);   // a sharp twitch now and then
        const z = 6 * Math.sin(tt * 7 + ph) + 18 * flick;
        const x = 6 * Math.sin(tt * 5.3 + ph * 1.3) + 8 * flick;
        E.t.rotation.set(E.b[0] - x * A, E.b[1] + E.sg * 4 * Math.sin(tt * 6.2 + ph) * A, E.b[2] - E.sg * z * A);
      }
    },
  };
}
