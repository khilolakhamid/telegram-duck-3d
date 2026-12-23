# Duck Chat (iOS, Swift)

The Telegram Duck prototype as a native iOS app: Telegram's chat screen with 3D ducks, written in Swift
(SwiftUI + SceneKit). It uses the models of this repository directly (`../models`, `../skins`), so every
model, skin and animation here is in the app, including the ones the screens don't show right now.

Laid out for iPhone 17 (402 × 874 pt), with sizes measured from Telegram iOS screenshots and the Figma file.

## Open and run

1. Open `DuckChat/DuckChat.xcodeproj` in Xcode 16 or newer.
2. Xcode fetches the two Swift packages by itself:
   - [GLTFKit2](https://github.com/warrenm/GLTFKit2) — loads the `.glb` files into SceneKit;
   - [Lottie](https://github.com/airbnb/lottie-spm) — plays the animated sticker on the Custom Name page.
3. Pick your Team under *Signing & Capabilities*, choose an iPhone (iOS 17 or later) and run.

## What is in it

| Screen | What it does |
|---|---|
| Chat | Wallpaper, header (back, Chloe · online / typing…, avatar), bubbles with tails, emoji-only messages shown big |
| Composer | Three Telegram states: empty (attach, sticker icon, mic) → typing (emoji + blue send capsule) → several lines (attach becomes a pill with the AI button, expand button, up to 5 lines) |
| Chloe's duck (left, Sister skin) | Tap: Quack and opens the duck sheet. Hold: Pet. Hold and move: drag it, it dances; let go: it glides to the nearer edge. Swipe: turns it, it turns back |
| Our egg (right) | Hidden until **Unlock My Duck**. Rocks and hops (Idle). Swipe turns it, hold and move drags it, a tap opens the egg sheet |
| Duck sheet | The duck turning among sparkles in its own colours, level badge (12) + name (Daisy for Sister, Duck otherwise), the six features, **Unlock My Duck** with a light sweep |
| Feature cards | Swipe between six pages over a still gradient: Duck Evolution (walking feet), Reactions (a phone: we reply with ❤️, the duck sends a kiss), Typing Buddy (the duck types along), Unique Skins (the duck turns left / right, the skin changes three times per swing), Animations (a wheel with Workout, 6 7, Snowman), Custom Name (a phone: "Jack" is typed into Duck Name, with the animated sticker) |
| Egg sheet | Telegram Rating-style card: the level bubble rides on the bar as it fills, leans and swings, the number goes up; three tasks; **Got It** |

### Also in the project (not shown on a screen right now)

- All skins: Black Duck, Froggy, Little Devil, Rag Doll, Tiger, Sister, Zombie, Dude — with their effects
  ported from `skins/*/*.js`: tiger ears, froggy eyelids, rag-doll pins, zombie brain, dude propeller, Sister's glitter bow.
- All clips: LookAround, Dance, Laugh, Kiss, Sad, Quack, Pet, Typing (with its keyboard and blue key tint),
  SixSeven, Snowman, Workout (with their props), and the egg's Idle.
- Default animations (`DuckChatState.chloeIdle`), skins (`chloeSkin`), reactions (`chloeReacts(_:)`),
  Chloe typing (`chloeStartsTyping()`), emoji reactions (`EmojiReactions`), our duck after the egg (`myDuckStage = .duck`):
  it types while our message is longer than one line and reacts to the emoji we send.

## Folders

```
DuckChat/
├── App/          app entry, the shared state (chat, ducks, sheets)
├── Chat/         chat screen, header, bubbles, the two ducks on the chat and their gestures, emoji → reaction
├── Composer/     message composer and its three states
├── Duck3D/       3D: .glb loading, animation clips and mixer (cross-fades, one-shot clips, blending),
│                 the duck rig (skins, props, keyboard, typing, turning), skin effects, the egg, light and camera
├── Sheets/       duck sheet, feature list, level badge, sparkles, Unlock button
├── Features/     feature card and its six pages, demo phone
├── Evolution/    egg sheet and the level-up bubble
├── Theme/        colours, gradients, type, glass background, design canvas (402 × 874)
└── Resources/    icons and wallpaper (from Figma / Telegram), feature gradient, Lottie sticker
../models, ../skins   the 3D models, copied into the app as folders
```
