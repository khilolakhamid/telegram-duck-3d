// Blinking eyelids for the "froggy" skin (three.js).
//
// froggy.glb keeps the original Eye_L / Eye_R nodes (hidden), so the clips from models/duck.glb still
// animate them: when the duck blinks, a clip squashes those eyes vertically. This module reads that
// squash every frame and closes the skin's own eyelids (Skin_Lid_Upper_* / Skin_Lid_Lower_*) to match:
// the upper lid comes down, the lower lid comes up a little, they meet, then return to their pose.
//
// Usage:
//   import { enableFroggy } from './skins/froggy/froggy.js';
//   const skin = await new GLTFLoader().loadAsync('skins/froggy/froggy.glb');
//   const froggy = enableFroggy(skin.scene);
//   // in the render loop (after mixer.update):
//   froggy.update();

export function enableFroggy(root) {
  const eyes = [];
  for (const side of ['L', 'R']) {
    const eyeRoot = root.getObjectByName('Skin_Eye_' + side);
    const up = root.getObjectByName('Skin_Lid_Upper_' + side);
    const low = root.getObjectByName('Skin_Lid_Lower_' + side);
    if (!eyeRoot || !up || !low) continue;
    const src = root.getObjectByName(eyeRoot.userData.blinkEye || ('Eye_' + side));
    if (!src) continue;
    const b = up.userData.blink || {};
    eyes.push({
      src, up, low,
      restY: eyeRoot.userData.restScaleY || src.scale.y || 1,
      upBase: b.baseX ?? up.rotation.x,
      lowBase: (low.userData.blink || {}).baseX ?? low.rotation.x,
      gap: Math.max(0, Math.PI - (b.thetaUp || 0) - (b.thetaLow || 0) - 0.05),
      hasLow: (b.thetaLow || 0) > 0,
    });
  }
  return {
    update() {
      for (const E of eyes) {
        const k = E.src.scale.y / E.restY;
        const blink = Math.min(1, Math.max(0, (1 - k) / 0.85));
        E.up.rotation.x = E.upBase + blink * E.gap * (E.hasLow ? 0.72 : 1);
        E.low.rotation.x = E.lowBase - blink * E.gap * 0.28;
      }
    },
  };
}
