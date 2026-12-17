# Telegram Duck 3D

A lightweight, low-poly 3D rubber duck with built-in animations, ready to drop into a web or mobile app (three.js, Babylon.js, Unity glTFast, Godot, etc.).

```
models/
├── duck.glb       # the model + all animations in one file (glTF 2.0 binary)
├── keyboard.glb   # mini keyboard prop, used only by the Typing animation
└── six-seven.glb  # big glossy 3D "6" and "7", used only by the SixSeven animation
```

## Model

| | |
|---|---|
| Format | glTF 2.0 binary (`.glb`), no external files |
| File size | ~520 KB |
| Triangles | ~9,000 for the duck itself (plus a tear and a heart used by effects) |
| Textures | none: colours come from PBR materials |
| Shading | smooth normals |
| Units / axes | Y up, the duck faces +Z, base sits on y = 0, height ≈ 1.13 |

### Node hierarchy

```
Duck                    root: whole-body motion (dance, laugh, sad...)
├── Body
└── Head                pivot at the neck
    ├── Head_Mesh
    ├── Bill_Upper      pivot at the mouth corner
    ├── Bill_Lower      pivot at the mouth corner (the jaw)
    ├── Mouth_Inside    dark mouth cavity, hidden while the beak is closed
    ├── Tongue
    ├── Eye_R / Eye_L   right / left from the duck's point of view
    ├── Tear_Laugh_R1..3, Tear_Laugh_L1..3
    ├── Tear_Sad_R, Tear_Sad_L
    ├── Cheek_Mark_R, Cheek_Mark_L   cheekbone shadows, used only by Gigachad
└── Heart
```

Effect objects (tears, heart, cheek marks) have scale 0 at rest, so they are invisible until an animation shows them.

`Head_Mesh` has one morph target, `Gigachad_Jaw` (square muscular jaw). Its weight is 0 at rest and is driven only by the `Gigachad` clip.

### Materials

`Rubber_Yellow`, `Beak_Orange`, `Cheek_Mark` (small texture with transparency), `Eye_Glossy`, `Mouth_Dark`, `Tongue_Pink`, `Tear_Blue`, `Heart_Red`.

## Animations

All clips are stored in `duck.glb`, sampled at 30 fps. Looping clips start and end in the same pose.

| Clip | Duration | Loop | What it does | Suggested trigger |
|---|---|---|---|---|
| `LookAround` | 6.5 s | yes | Bird-like idle: sharp glances down and to the sides, head tilt, blinks | default idle |
| `Dance` | 4.0 s | yes | Rocks side to side in place (120 BPM), small bounce, head nods, a quack at the end of each phrase. No turning, stays on the spot | button / event |
| `Laugh` | 3.2 s | yes | Squinting eyes, "ha-ha-ha" beak, body shakes, tears of joy | button / event |
| `Kiss` | 3.8 s | yes | Leans in, puckers the beak, "mwah", winks, one red heart floats up | button / event |
| `Sad` | 5.2 s | yes | Head droops, heavy eyelids, sigh, a tear rolls down each cheek | button / event |
| `Quack` | 0.95 s | no | Double beak open-close | short tap on the duck |
| `Pet` | 3.6 s | yes | Eyes half-close, head pushes up into the hand and nuzzles, feathers fluff | press and hold on the duck |
| `SixSeven` | 1.9 s | yes | The "6 7" meme: soft little hops from one foot to the other, rocking side to side, head nods after each touch-down. Smooth seamless loop. Needs `six-seven.glb` (see below) | button / event |
| `Gigachad` | 4.8 s | yes | Turns to the viewer and lifts the head, chest out, squints, the bill narrows and one corner pulls up (mewing), the lower face turns into a soft square jaw and cheekbone shadows appear, then it relaxes back. **Default duck only** (see below) | button / event |
| `Typing` | 6.56 s | yes | Leans slightly toward the keyboard and watches it while the keys press themselves in quick "words", with the long key between words. Needs `keyboard.glb` (see below) | button / event |

## Keyboard prop (`keyboard.glb`)

The keyboard exists only in the `Typing` animation: add it to the scene when `Typing` starts and remove it (or hide it) when any other animation plays. It is a separate file so the duck stays light and every skin can use it too.

| | |
|---|---|
| File size | ~24 KB |
| Triangles | ~3,500 |
| Layout | 2 rows × 4: the row nearest the duck is a side key, one long key, a side key; the far row has 4 keys. No labels |
| Placement | already positioned in the duck's space (on the floor in front of the duck, z ≈ 0.56): add it to the same parent as the duck, with the same transform |

```
Keyboard
├── Keyboard_Base
├── Key_Row1_Left, Key_Long, Key_Row1_Right   row nearest the duck
└── Key_Row2_1 .. Key_Row2_4                  far row
```

Materials: `Keyboard_Case`, `Keyboard_Key` (shared by all keys).

`keyboard.glb` has its own `Typing` clip (the key presses). It has the same length as the duck's `Typing` clip, so start both at the same moment and they stay in sync.

**Blue tint on pressed keys.** glTF animations can't change colours, so the soft blue tint is done in code: give every key its own material copy and tint it by how far the key is pressed down.

```js
const kbGltf = await new GLTFLoader().loadAsync('models/keyboard.glb');
const keyboard = kbGltf.scene;
const kbMixer = new THREE.AnimationMixer(keyboard);
const kbTyping = kbMixer.clipAction(kbGltf.animations[0]);

const KEY = new THREE.Color('#fbf7f3'), TINT = new THREE.Color('#4da3ff');
const keys = [];
keyboard.traverse((o) => {
  if (o.isMesh && o.name.startsWith('Key_')) {
    o.material = o.material.clone();
    keys.push({ mesh: o, restY: o.position.y, glow: 0 });
  }
});

function startTyping() {
  duck.parent.add(keyboard);               // keyboard appears only while typing
  playMood('Typing');                      // duck clip
  kbTyping.reset().play();                 // key clip, same length
}
function stopTyping() {
  kbTyping.stop();
  keyboard.removeFromParent();
}

// in the render loop, after mixer.update(dt) and kbMixer.update(dt)
for (const k of keys) {
  const pressed = Math.min(1, (k.restY - k.mesh.position.y) / 0.043);  // 0..1 (full press = 0.043)
  k.glow = Math.max(pressed, k.glow * Math.pow(0.012, dt));            // fades out after release
  k.mesh.material.color.copy(KEY).lerp(TINT, 0.5 * k.glow);
  k.mesh.material.emissive.copy(TINT).multiplyScalar(0.4 * k.glow);
}
```

## "6 7" numbers (`six-seven.glb`)

The numbers exist only in the `SixSeven` animation: add them when `SixSeven` starts and remove them when any other animation plays, the same way as the keyboard.

| | |
|---|---|
| File size | ~65 KB |
| Triangles | ~2,350 |
| Look | glossy 3D numbers, purple `6` on the duck's right (left of the screen), blue `7` on its left, light-cyan sheen towards the top (vertex colours) |
| Placement | already positioned in the duck's space: add it to the same parent as the duck, with the same transform |

```
SixSeven
├── Number_6_Anchor
│   └── Number_6
└── Number_7_Anchor
    └── Number_7
```

Materials: `Number_6_Glossy`, `Number_7_Glossy` (clearcoat).

`six-seven.glb` has its own `SixSeven` clip: the numbers bob up and down in turn, like the hands in the meme, in time with the duck's hops. It has the same length as the duck's `SixSeven` clip, so start both at the same moment.

```js
const ssGltf = await new GLTFLoader().loadAsync('models/six-seven.glb');
const sixSeven = ssGltf.scene;
const ssMixer = new THREE.AnimationMixer(sixSeven);
const ssClip = ssMixer.clipAction(ssGltf.animations[0]);

function startSixSeven() {
  duck.parent.add(sixSeven);   // numbers appear only for this animation
  playMood('SixSeven');
  ssClip.reset().play();
}
function stopSixSeven() {
  ssClip.stop();
  sixSeven.removeFromParent();
}
// in the render loop: ssMixer.update(dt);
```

## Gigachad: default duck only

The `Gigachad` clip is made for `models/duck.glb` only. It uses the `Gigachad_Jaw` morph target and the `Cheek_Mark_*` nodes, which exist only in this file, so don't play it on the skins in `skins/`: hide the Gigachad button (or skip the clip) while a skin is shown.

```js
const canGigachad = !currentSkin;   // only the plain duck
if (canGigachad) playMood('Gigachad');
```

## Usage (three.js)

```js
import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';

const gltf = await new GLTFLoader().loadAsync('models/duck.glb');
const duck = gltf.scene;
scene.add(duck);

const mixer = new THREE.AnimationMixer(duck);
const clip = (name) => mixer.clipAction(THREE.AnimationClip.findByName(gltf.animations, name));

// idle loop
let current = clip('LookAround');
current.play();

// switch between looping moods with a short cross-fade
function playMood(name) {
  const next = clip(name);
  next.reset().play();
  current.crossFadeTo(next, 0.3, false);
  current = next;
}

// one-shot quack on tap, played on top of the current mood
function quack() {
  const a = clip('Quack');
  a.setLoop(THREE.LoopOnce, 1);
  a.clampWhenFinished = false;
  a.reset().play();
}

// in the render loop
mixer.update(clock.getDelta());
```

Tips:
- **Tap vs. hold.** On `pointerdown` on the duck, start a ~300 ms timer. Release before it fires with little movement: play `Quack`. Timer fires: cross-fade to `Pet` and back to the previous mood on `pointerup`.
- **Lighting.** The eyes and rubber look best with an environment map (e.g. three.js `RoomEnvironment`) plus one directional light.
- **Smaller file.** If you need it smaller, compress with [glTF-Transform](https://gltf-transform.dev/) (`gltf-transform meshopt models/duck.glb duck.min.glb`); the app then needs the Meshopt decoder.
