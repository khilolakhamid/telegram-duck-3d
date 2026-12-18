// Propeller spin for the "dude" skin (three.js).
//
// dude.glb has the same nodes as models/duck.glb, so the clips from duck.glb play on it unchanged.
// The skin adds a propeller cap; this module slowly spins the propeller (Skin_Propeller).
//
// Usage:
//   import { enableDude } from './skins/dude/dude.js';
//   const skin = await new GLTFLoader().loadAsync('skins/dude/dude.glb');
//   const dude = enableDude(skin.scene);
//   // in the render loop:
//   dude.update(dt);

export function enableDude(root) {
  const prop = root.getObjectByName('Skin_Propeller');
  const speed = prop?.userData?.spin ?? 0.7;
  return {
    update(dt) {
      if (prop) prop.rotation.y += Math.min(dt || 0, 0.1) * 2.2 * speed;
    },
  };
}
