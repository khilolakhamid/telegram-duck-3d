// Eye-lamp glow for the "steampunk" skin (three.js).
//
// steampunk.glb stores the eye lamps in a static, glowing state. A .glb can't store
// animated light, so this module brings them to life at runtime:
//   - the working lamp (Skin_EyeLamp_R) glows brightly and "breathes" with a slight filament flicker;
//   - the broken lamp (Skin_EyeLamp_L) barely smoulders and sparks now and then;
//   - each lamp gets a small point light that tints the face around it.
// The settings saved in the .glb (node extras "eyeLamp") are used by default.
//
// Usage:
//   import { enableSteampunk } from './skins/steampunk/steampunk.js';
//   const skin = await new GLTFLoader().loadAsync('skins/steampunk/steampunk.glb');
//   const lamps = enableSteampunk(skin.scene);
//   // in the render loop:
//   lamps.update(clock.getDelta());
//
// Tip: for a real glow around the lamps add an UnrealBloomPass (three/addons/postprocessing)
// with a high threshold (~0.9) — only the bright lamp glass will bloom.

import * as THREE from 'three';

export function enableSteampunk(root, opts = {}) {
  const lamps = [];
  root.traverse((o) => {
    const cfg = o.userData && o.userData.eyeLamp;
    if (!cfg) return;
    const glass = o.getObjectByName('EyeLamp_Glass'), glow = o.getObjectByName('EyeLamp_Glow');
    if (glass) glass.material = glass.material.clone();
    if (glow) { glow.material = glow.material.clone(); glow.material.blending = THREE.AdditiveBlending; glow.material.depthWrite = false; }
    const light = new THREE.PointLight(new THREE.Color(cfg.color), 0, 0.6, 1.6);
    light.position.y = 0.04; o.add(light);
    lamps.push({ cfg: { ...cfg, ...opts }, glass, glow, light });
  });

  let t = 0;
  return {
    lamps,
    update(dt) {
      t += dt;
      for (const L of lamps) {
        const c = L.cfg, kG = c.gGlass / 100, kC = c.core / 100, kL = c.light / 100;
        let g;
        if (c.broken) { // mostly dark, random short sparks
          const blk = Math.floor(t * 14), h = Math.abs(Math.sin(blk * 12.9898) * 43758.5453) % 1, h2 = Math.abs(Math.sin(blk * 78.233) * 12345.678) % 1;
          g = (h > .86 ? .35 + .6 * h2 : .03 + .04 * h2) * c.glow / 100;
        } else {        // bright, soft breathing + tiny filament flicker
          const ph = t * 2.2 * c.speed / 100, wave = .5 + .5 * (.75 * Math.sin(ph) + .25 * Math.sin(ph * .37 + 1.3));
          const flick = .96 + .04 * Math.sin(t * 31) * Math.sin(t * 11.7);
          g = (1 - c.depth / 100 * (1 - wave)) * flick * c.glow / 100;
        }
        if (L.glass) L.glass.material.emissiveIntensity = Math.min(2.4, (c.broken ? .05 : .15) + .9 * g) * kG;
        if (L.glow) L.glow.material.opacity = Math.min(1, (.25 + .75 * g) * kC);
        L.light.intensity = .45 * g * kL;
      }
    },
  };
}
