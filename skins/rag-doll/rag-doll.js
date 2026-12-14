// Push-pin animation for the "rag-doll" skin (three.js).
//
// rag-doll.glb stores every push pin at rest. A .glb can't store this procedural motion,
// so this module adds it at runtime: the pins take turns (Pin_1, Pin_2, …) — each one slowly
// pulls out of the fabric so the needle shows, jabs back in a little deeper, then settles.
// Pins move along their own axis, so a tilted pin pokes at its own angle.
// The settings saved in the .glb (node "Skin_Pins_Body", extras "ragPins") are used by default;
// pass opts to override any of them: { anim, speed, amp, pause } (speed/amp/pause in %).
//
// Usage:
//   import { enableRagDoll } from './skins/rag-doll/rag-doll.js';
//   const skin = await new GLTFLoader().loadAsync('skins/rag-doll/rag-doll.glb');
//   const ragDoll = enableRagDoll(skin.scene);
//   // in the render loop (after mixer.update):
//   ragDoll.update(clock.getDelta());

import * as THREE from 'three';

export function enableRagDoll(root, opts = {}) {
  const host = root.getObjectByName('Skin_Pins_Body');
  const c = { anim: true, speed: 100, amp: 100, pause: 60, ...(host && host.userData.ragPins), ...opts };
  const pins = [];
  root.traverse(o => { const m = /^Pin_(\d+)$/.exec(o.name); if (m) pins.push({ o, i: +m[1] }); });
  pins.sort((a, b) => a.i - b.i);
  const list = pins.map(({ o }) => ({
    o,
    base: o.position.clone(),
    axis: o.userData.pin ? new THREE.Vector3().fromArray(o.userData.pin.axis) : new THREE.Vector3(0, 1, 0).applyQuaternion(o.quaternion),
  }));
  let t = 0;
  return {
    pins: list.map(p => p.o),
    update(dt) {
      if (!list.length) return;
      if (!c.anim) { list.forEach(p => p.o.position.copy(p.base)); return; }
      t += Math.min(dt, 0.1) * c.speed / 100;
      const slot = 1 + c.pause / 100, tt = t % (list.length * slot);
      list.forEach((p, i) => {
        const u = tt - i * slot; let off = 0;
        if (u >= 0 && u < 1) {
          const amp = p.o.scale.x * 1.1 * c.amp / 100;
          if (u < 0.45) { const e = u / 0.45; off = amp * e * e * (3 - 2 * e); }        // slowly pulls out
          else if (u < 0.55) off = amp + (-amp * 0.25 - amp) * ((u - 0.45) / 0.1);   // jabs back in, a bit deeper
          else off = -amp * 0.25 * (1 - (u - 0.55) / 0.45);                          // settles
        }
        p.o.position.copy(p.base).addScaledVector(p.axis, off);
      });
    },
  };
}
