// Brain motion and glow for the "zombie" skin (three.js).
//
// zombie.glb stores the brain at rest. A .glb can't store procedural motion, so this module adds it at runtime:
//   - floating: the brain gently rocks like on waves (left half down, right half up, a little forward/back);
//   - inertia: the brain behaves like something floating in a liquid-filled bowl — when the duck moves
//     (e.g. the Dance clip from models/duck.glb), it lags behind, tilts and wobbles, then settles;
//   - a pulsing pink glow with a small light that tints the rim of the head.
// The settings saved in the .glb (node "Skin_Brain", extras "zombieBrain") are used by default;
// pass opts to override any of them.
//
// Usage:
//   import { enableZombie } from './skins/zombie/zombie.js';
//   const skin = await new GLTFLoader().loadAsync('skins/zombie/zombie.glb');
//   const zombie = enableZombie(skin.scene);
//   // in the render loop (after mixer.update):
//   zombie.update(clock.getDelta());

import * as THREE from 'three';

export function enableZombie(root, opts = {}) {
  const host = root.getObjectByName('Skin_Brain');
  const brain = host && host.getObjectByName('Brain');
  const head = host && host.parent;
  if (!brain || !head) return { update() {} };
  const c = { ...host.userData.zombieBrain, ...opts };
  const U = new THREE.Vector3().fromArray(c.axisU), N = new THREE.Vector3().fromArray(c.axisN), V = new THREE.Vector3().fromArray(c.axisV);
  const p0 = brain.position.clone(), q0 = brain.quaternion.clone();
  brain.material = brain.material.clone();
  const mat = brain.material;
  const light = new THREE.PointLight(new THREE.Color(c.color), 0, 0.7, 1.4);
  light.position.copy(p0).addScaledVector(N, c.height * 0.6); host.add(light);

  const q = new THREE.Quaternion(), hp = new THREE.Vector3(), hq = new THREE.Quaternion(), hs = new THREE.Vector3();
  const S = { init: false, p: new THREE.Vector3(), q: new THREE.Quaternion(), v: new THREE.Vector3(), r: 0, wr: 0, pt: 0, wp: 0, y: 0, wy: 0 };
  let t = 0;

  return {
    update(dt) {
      if (!(dt > 0)) return;
      t += dt;
      const w = t * c.speed / 100;
      brain.position.copy(p0).addScaledVector(N, c.height * 0.12 * c.bob / 100 * Math.sin(w * 1.1 + 0.7));
      brain.quaternion.copy(q0);
      q.setFromAxisAngle(V, 0.12 * c.roll / 100 * Math.sin(w * 1.2)); brain.quaternion.premultiply(q);
      q.setFromAxisAngle(U, 0.08 * c.pitch / 100 * Math.sin(w * 0.8 + 1.9)); brain.quaternion.premultiply(q);

      // inertia: damped springs driven by the head's acceleration and rotation
      if (c.sens > 0) {
        const h = Math.min(dt, 1 / 30);
        head.updateWorldMatrix(true, false); head.matrixWorld.decompose(hp, hq, hs);
        if (S.init) {
          const vel = hp.clone().sub(S.p).divideScalar(dt), acc = vel.clone().sub(S.v).divideScalar(dt); S.v.copy(vel);
          acc.applyQuaternion(hq.clone().invert());
          const dq = S.q.clone().invert().multiply(hq), ang = 2 * Math.acos(Math.min(1, Math.abs(dq.w)));
          const ax = new THREE.Vector3(dq.x, dq.y, dq.z); if (ax.lengthSq() > 1e-12) ax.normalize(); if (dq.w < 0) ax.negate();
          const om = ax.multiplyScalar(ang / dt), k = c.sens / 100, kS = 30 * c.stiff / 100, cD = 2.2 * c.damp / 100;
          const f = { r: -acc.dot(U) * 0.6 * k - om.dot(V) * 2.6 * k, pt: acc.dot(V) * 0.6 * k + om.dot(U) * 2.6 * k, y: -om.dot(N) * 1.6 * k };
          for (const [a, wv] of [['r', 'wr'], ['pt', 'wp'], ['y', 'wy']]) {
            S[wv] += (f[a] * kS - kS * S[a] - cD * Math.sqrt(kS) * S[wv]) * h;
            S[a] = Math.max(-0.4, Math.min(0.4, S[a] + S[wv] * h));
          }
        }
        S.p.copy(hp); S.q.copy(hq); if (!S.init) { S.v.set(0, 0, 0); S.init = true; }
        q.setFromAxisAngle(V, S.r); brain.quaternion.premultiply(q);
        q.setFromAxisAngle(U, S.pt); brain.quaternion.premultiply(q);
        q.setFromAxisAngle(N, S.y); brain.quaternion.premultiply(q);
      }

      const g = c.glow / 100 * (0.75 + 0.25 * Math.sin(t * 2.4 * c.pulse / 100));
      mat.emissiveIntensity = Math.min(1.6, g * 0.95);
      light.intensity = 2.2 * g;
    },
  };
}
