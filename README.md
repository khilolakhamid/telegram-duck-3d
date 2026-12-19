# Telegram Duck 3D

A lightweight, low-poly 3D rubber duck with built-in animations, ready to drop into a web or mobile app (three.js, Babylon.js, Unity glTFast, Godot, etc.).

```
models/
├── duck.glb       # the model + all animations in one file (glTF 2.0 binary)
├── keyboard.glb   # mini keyboard prop, used only by the Typing animation
├── six-seven.glb  # big glossy 3D "6" and "7", used only by the SixSeven animation
├── snowfall.glb   # cartoon snowballs around the duck, used only by the Snowman animation
├── dumbbell.glb   # small dumbbell, used only by the Workout animation
└── egg.glb        # the egg: first evolution stage, before the duck hatches (separate object)
```

## Model

| | |
|---|---|
| Format | glTF 2.0 binary (`.glb`), no external files |
| File size | ~590 KB |
| Triangles | ~9,000 for the duck itself (plus effect objects: heart, the snowman copies and the carrot) |
| Textures | only one small snow texture (Snowman); everything else is plain PBR colours |
| Shading | smooth normals |
| Units / axes | Y up, the duck faces +Z, base sits on y = 0, height ≈ 1.13 |

### Node hierarchy

```
Duck                    root: whole-body motion (dance, laugh, sad...)
├── Body
├── Snowman_Body        snow copy of the body, used only by Snowman
└── Head                pivot at the neck
    ├── Head_Mesh
    ├── Bill_Upper      pivot at the mouth corner
    ├── Bill_Lower      pivot at the mouth corner (the jaw)
    ├── Mouth_Inside    dark mouth cavity, hidden while the beak is closed
    ├── Tongue
    ├── Eye_R / Eye_L   right / left from the duck's point of view
    ├── Snowman_Head    snow copy of the head, used only by Snowman
    ├── Carrot          carrot nose, used only by Snowman
└── Heart
```

Effect objects (heart, snowman parts, carrot) have scale 0 at rest, so they are invisible until an animation shows them.

### Materials

`Rubber_Yellow`, `Beak_Orange`, `Snow` (small soft snow texture), `Carrot_Orange`, `Eye_Glossy`, `Mouth_Dark`, `Tongue_Pink`, `Heart_Red`.

## Animations

All clips are stored in `duck.glb`, sampled at 30 fps. Looping clips start and end in the same pose.

| Clip | Duration | Loop | What it does | Suggested trigger |
|---|---|---|---|---|
| `LookAround` | 6.5 s | yes | Bird-like idle: sharp glances down and to the sides, head tilt, blinks | default idle |
| `Dance` | 4.0 s | yes | Rocks side to side in place (120 BPM), small bounce, head nods, a quack at the end of each phrase. No turning, stays on the spot | button / event |
| `Laugh` | 3.2 s | yes | Squinting eyes, "ha-ha-ha" beak, body shakes | button / event |
| `Kiss` | 3.8 s | yes | Leans in, puckers the beak, "mwah", winks, one red heart floats up | button / event |
| `Sad` | 5.2 s | yes | Head droops, heavy eyelids, sigh | button / event |
| `Quack` | 0.95 s | no | Double beak open-close | short tap on the duck |
| `Pet` | 3.6 s | yes | Eyes half-close, head pushes up into the hand and nuzzles, feathers fluff | press and hold on the duck |
| `SixSeven` | 1.9 s | yes | The "6 7" meme: soft little hops from one foot to the other, rocking side to side, head nods after each touch-down. Smooth seamless loop. Needs `six-seven.glb` (see below) | button / event |
| `Snowman` | 14.8 s | yes | Cartoon snow falls around the duck. It looks up at the snow, then straight ahead, shivers from the cold, and suddenly turns into a snowman (snow body and head, carrot nose, the bill disappears). Then it shakes itself off: snow chunks fly in all directions and it is a duck again. Needs `snowfall.glb` (see below) | button / event |
| `Workout` | 3.9 s | yes | Lifts a dumbbell at its side (no arm, the dumbbell moves by itself): a slow heavy lift with trembling, squeezed eyes (one more than the other), frowning, pressed bill and puffed cheeks, holds it up, lowers it, then a small "phew" with the beak. Needs `dumbbell.glb` (see below) | button / event |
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

## Snowfall prop (`snowfall.glb`)

The snowballs exist only in the `Snowman` animation: add the prop when `Snowman` starts and remove it when any other animation plays, the same way as the keyboard and the numbers.

| | |
|---|---|
| File size | ~110 KB |
| Contents | 8 falling snowballs and 18 snow chunks (all the same small sphere mesh, material `Snowball_White`) |
| Placement | already positioned in the duck's space: add it to the same parent as the duck, with the same transform |

```
Snowfall
├── Snowball_1..8       fall from above around the duck; one that touches the head stops and melts
└── Snow_Chunk_1..18    fly off the duck when it shakes the snow off
```

`snowfall.glb` has its own `Snowman` clip with the same length as the duck's `Snowman` clip (14.8 s), so start both at the same moment.

```js
const snowGltf = await new GLTFLoader().loadAsync('models/snowfall.glb');
const snowfall = snowGltf.scene;
const snowMixer = new THREE.AnimationMixer(snowfall);
const snowClip = snowMixer.clipAction(snowGltf.animations[0]);

function startSnowman() {
  duck.parent.add(snowfall);   // snow appears only for this animation
  playMood('Snowman');
  snowClip.reset().play();
}
function stopSnowman() {
  snowClip.stop();
  snowfall.removeFromParent();
}
// in the render loop: snowMixer.update(dt);
```

## Dumbbell prop (`dumbbell.glb`)

The dumbbell exists only in the `Workout` animation: add it when `Workout` starts and remove it when any other animation plays, the same way as the other props.

| | |
|---|---|
| File size | ~60 KB |
| Look | dark grey rounded plates, light metal bar (materials `Dumbbell_Plate`, `Dumbbell_Bar`) |
| Placement | already positioned in the duck's space: add it to the same parent as the duck, with the same transform |

```
Dumbbell
├── Dumbbell_Bar
└── Dumbbell_Plates
```

`dumbbell.glb` has its own `Workout` clip with the same length as the duck's `Workout` clip (3.9 s), so start both at the same moment. The body sway is already baked into the dumbbell's motion, so it also works with the skins.

```js
const dbGltf = await new GLTFLoader().loadAsync('models/dumbbell.glb');
const dumbbell = dbGltf.scene;
const dbMixer = new THREE.AnimationMixer(dumbbell);
const dbClip = dbMixer.clipAction(dbGltf.animations[0]);

function startWorkout() {
  duck.parent.add(dumbbell);   // the dumbbell appears only for this animation
  playMood('Workout');
  dbClip.reset().play();
}
function stopWorkout() {
  dbClip.stop();
  dumbbell.removeFromParent();
}
// in the render loop: dbMixer.update(dt);
```

## Egg (`egg.glb`)

The egg is the first evolution stage: the egg comes first, then it becomes the duck. It is a separate object, not a prop: it does not use the duck's nodes, animations or skins, and it is shown on its own (instead of the duck).

| | |
|---|---|
| File size | ~320 KB |
| Triangles | ~10,400 |
| Look | cream shell with soft beige speckles, matte (material `Egg_Shell`, one 1024×512 colour texture with the speckles baked in) |
| Units / axes | Y up, base sits on y = 0, height ≈ 0.93 (same scale as the duck) |

```
Egg           root: rocking, hops and squash (animated)
└── Egg_Mesh
```

Animation: one looping clip, `Idle` (10 s): the egg slowly rocks from side to side and hops twice per loop (crouch, small jump, landing squash and a little wobble). Play it on repeat.

```js
const eggGltf = await new GLTFLoader().loadAsync('models/egg.glb');
const egg = eggGltf.scene;
scene.add(egg);
const eggMixer = new THREE.AnimationMixer(egg);
eggMixer.clipAction(eggGltf.animations[0]).play();   // Idle, loops
// in the render loop: eggMixer.update(dt);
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
