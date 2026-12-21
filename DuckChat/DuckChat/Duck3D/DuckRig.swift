import SceneKit
import UIKit
import simd

/// One duck on screen: the model (default duck or a skin), its animations, its props, its skin effect,
/// and a turntable that turns it left / right (separate from the clips, which move the duck's own nodes).
///
/// Used everywhere a duck is shown: the chat, the sheet, the feature pages.
@MainActor
final class DuckRig {
    /// Add this node to a scene. Turning it turns the duck.
    let turntable = SCNNode()

    private(set) var skin: DuckSkin
    private(set) var model: SCNNode
    private var mixer: AnimationMixer
    private let clips: [String: AnimationClip]
    private let duckModel: GLTFModel

    /// The clip the duck is in now, and the one it goes back to after petting / dragging.
    private(set) var mood: AnimationAction!
    private var idleAction: AnimationAction!
    private(set) var defaultIdle: DuckIdle

    private(set) var isPetting = false
    private(set) var isDragging = false
    private var typingActive = false
    private var typingEnding = false

    private var effect: SkinEffect?
    private var props: [DuckIdle: Prop] = [:]
    private var keyboard: Keyboard?
    private var snow: SnowDuck?
    private var headExtras: HeadExtras?

    /// Turning: follows the finger fast, goes back to `defaultTurn` with a slow ease-in-out.
    var defaultTurn: Float
    private var targetTurn: Float
    private var homeTween: (from: Float, t: Float, duration: Float)?
    /// When false the duck keeps its rest pose (Unique Skins showcase: no dance, only the skin changes).
    var isAnimated = true

    var onMoodChange: ((String) -> Void)?

    // MARK: building

    static func make(skin: DuckSkin = .default, idle: DuckIdle = .lookAround, defaultTurn: Float = 0, withKeyboard: Bool = true) async throws -> DuckRig {
        let lib = ModelLibrary.shared
        let duck = try await lib.model(ModelPath.duck)
        let skinModel: GLTFModel
        if skin == .default { skinModel = duck } else { skinModel = try await lib.model(skin.modelPath) }
        let rig = DuckRig(duck: duck, skin: skin, skinModel: skinModel, idle: idle, defaultTurn: defaultTurn)
        if withKeyboard, let kb = try? await lib.model(ModelPath.keyboard) { rig.keyboard = Keyboard(model: kb) }
        await rig.loadProp(idle)
        return rig
    }

    private init(duck: GLTFModel, skin: DuckSkin, skinModel: GLTFModel, idle: DuckIdle, defaultTurn: Float) {
        duckModel = duck
        var clips = duck.clips
        if let typing = clips[DuckClip.typing] {
            clips[DuckClip.typingEnd] = typing.subclip(DuckClip.typingEnd, from: DuckClip.typingLoopEnd, to: typing.duration)
        }
        self.clips = clips
        self.skin = skin
        self.defaultIdle = idle
        self.defaultTurn = defaultTurn
        self.targetTurn = defaultTurn
        model = skinModel.instantiate()
        model.setLightCategory(DuckStage.duckCategory)
        mixer = AnimationMixer(root: model)
        turntable.addChildNode(model)
        currentTurn = defaultTurn
        turntable.simdOrientation = simd_quatf(angle: defaultTurn, axis: [0, 1, 0])
        effect = SkinEffects.make(for: skin, root: model, model: skinModel)
        headExtras = HeadExtras(root: model, mixer: mixer)
        mood = action(idle.rawValue)
        mood.reset().play()
        idleAction = mood
    }

    private func action(_ name: String) -> AnimationAction {
        guard let clip = clips[name] else { return mixer.action(AnimationClip(name: name, duration: 1, tracks: [])) }
        let a = mixer.action(clip)
        if let r = DuckReaction(rawValue: name), r.playsOnce { a.loop = .once; a.clampWhenFinished = true }
        if name == DuckClip.typing || name == DuckClip.typingEnd { a.loop = .once; a.clampWhenFinished = true }
        return a
    }

    // MARK: moods

    private func playMood(_ next: AnimationAction, force: Bool = false) {
        guard next !== mood else { return }
        // nothing replaces Typing while the other person is typing, and Typing starts only from startTyping()
        if !force && (typingActive || next.clip.name == DuckClip.typing) { return }
        next.reset().play()
        mixer.crossFade(from: mood, to: next, duration: DuckClip.crossFade)
        mood = next
        syncKeyboard()
        syncProps()
        onMoodChange?(next.clip.name)
    }

    /// Short tap: a double beak open-close on top of whatever the duck is doing.
    func quack() {
        let a = action(DuckClip.quack)
        a.loop = .once
        a.clampWhenFinished = false
        a.reset().play()
    }

    /// Laugh / Kiss / Sad play once (pressing again plays again), Quack on top, Typing toggles.
    func react(_ r: DuckReaction) {
        switch r {
        case .quack: quack()
        case .typing: typingActive ? stopTyping() : startTyping()
        default:
            guard !typingActive else { return }
            let a = action(r.rawValue)
            if a === mood { a.reset().play() } else { playMood(a) }
        }
    }

    /// Press and hold: the duck pushes its head into the hand.
    func startPet() { isPetting = true; idleAction = mood; playMood(action(DuckClip.pet)) }
    func stopPet() { guard isPetting else { return }; isPetting = false; playMood(idleAction) }

    /// Held, then moved: picked up, dances while being dragged.
    func startDrag() { isPetting = false; isDragging = true; playMood(action(DuckClip.dance)) }
    func stopDrag() { guard isDragging else { return }; isDragging = false; playMood(idleAction) }

    /// While the other person types: leans in and types on its little keyboard until the message arrives.
    func startTyping() {
        if typingActive && !typingEnding { return }
        typingActive = true; typingEnding = false
        playMood(action(DuckClip.typing), force: true)
    }
    func stopTyping() { if typingActive { typingEnding = true } }
    var isTyping: Bool { typingActive }

    /// Default animation (LookAround, or a bought one: 6 7, Snowman, Workout).
    func setIdle(_ idle: DuckIdle) async {
        await loadProp(idle)
        let wasIdle = mood.clip.name == defaultIdle.rawValue
        defaultIdle = idle
        if wasIdle && !typingActive && !isPetting && !isDragging { playMood(action(idle.rawValue)); idleAction = mood }
        else if idleAction.clip.name != DuckClip.pet { idleAction = action(idle.rawValue) }
    }

    // MARK: skins

    func setSkin(_ newSkin: DuckSkin) async throws {
        guard newSkin != skin else { return }
        let m: GLTFModel
        if newSkin == .default { m = duckModel } else { m = try await ModelLibrary.shared.model(newSkin.modelPath) }
        let moodName = mood.clip.name, idleName = idleAction.clip.name, t = mood.time
        mixer.stopAll()
        model.removeFromParentNode()
        model = m.instantiate()
        model.setLightCategory(DuckStage.duckCategory)
        turntable.addChildNode(model)
        mixer = AnimationMixer(root: model)
        mood = action(moodName)
        mood.reset().play()
        if moodName.hasPrefix(DuckClip.typing) { mood.time = t }   // keep typing exactly where it was
        idleAction = action(idleName)
        effect = SkinEffects.make(for: newSkin, root: model, model: m)
        headExtras = HeadExtras(root: model, mixer: mixer)
        skin = newSkin
        if newSkin == .default { snow?.node.removeFromParentNode(); snow = nil }
    }

    // MARK: turning

    /// Swipe / twist / wheel: turn by `radians` right away.
    func turn(by radians: Float) { targetTurn += radians; homeTween = nil }

    /// Let go: turn back to the default angle, the short way round
    /// (0.9 s for a small turn, up to 1.5 s from facing backwards).
    func returnHome() {
        var d = fmodf(currentTurn - defaultTurn, 2 * .pi)
        if d > .pi { d -= 2 * .pi }
        if d < -.pi { d += 2 * .pi }
        currentTurn = defaultTurn + d
        targetTurn = defaultTurn
        homeTween = (currentTurn, 0, 0.9 + 0.6 * abs(d) / .pi)
    }

    private var currentTurn: Float = 0 {
        didSet { turntable.simdOrientation = simd_quatf(angle: currentTurn, axis: [0, 1, 0]) }
    }

    func setTurn(_ radians: Float) { targetTurn = radians; currentTurn = radians; homeTween = nil }

    // MARK: per frame

    func update(dt: Float) {
        if isAnimated {
            mixer.update(Double(dt))
            stepTyping()
            if let r = DuckReaction(rawValue: mood.clip.name), r.playsOnce, mood.isFinished, !isPetting, !isDragging {
                playMood(action(defaultIdle.rawValue))   // reaction finished: back to the default animation
            }
            if skin != .default { headExtras?.fit() }
            effect?.update(dt: dt, petWeight: mixer.existing(DuckClip.pet)?.effectiveWeight ?? 0)
            stepProps()
            stepSnowSkin()
            keyboard?.step(dt: dt, time: mood.clip.name == DuckClip.typingEnd ? DuckClip.typingLoopEnd + mood.time : mood.time)
        } else {
            effect?.update(dt: dt, petWeight: 0)
        }
        if let tw = homeTween {
            let t = min(1, tw.t + dt / tw.duration)
            homeTween = t >= 1 ? nil : (tw.from, t, tw.duration)
            currentTurn = tw.from + (defaultTurn - tw.from) * easeInOut(t)
        } else {
            currentTurn += (targetTurn - currentTurn) * min(1, dt * 12)   // follows the finger
        }
    }

    private func stepTyping() {
        guard typingActive else { return }
        let name = mood.clip.name
        if name == DuckClip.typing && !typingEnding && mood.time > DuckClip.typingLoopEnd {
            mood.time -= DuckClip.typingLoopEnd - DuckClip.typingLoopStart
            if mood.isFinished { mood.reset().play() }
        }
        if name == DuckClip.typing && typingEnding {
            // message arrived: blend into the ending (straighten up) instead of waiting for the loop
            playMood(action(DuckClip.typingEnd), force: true)
        } else if name == DuckClip.typingEnd && mood.time >= DuckClip.typingDone - DuckClip.typingLoopEnd {
            typingActive = false; typingEnding = false
            playMood(action(defaultIdle.rawValue), force: true)
            idleAction = mood
        }
    }

    // MARK: props (6 7 numbers, snowfall, dumbbell): shown only while their clip plays, kept in step with it

    private final class Prop {
        let node: SCNNode
        let mixer: AnimationMixer
        let action: AnimationAction
        init(model: GLTFModel) {
            node = model.instantiate()
            node.setLightCategory(DuckStage.propCategory)
            mixer = AnimationMixer(root: node)
            action = mixer.action(model.clips.values.first ?? AnimationClip(name: "Prop", duration: 1, tracks: []))
        }
    }

    private func loadProp(_ idle: DuckIdle) async {
        guard props[idle] == nil, let path = idle.propPath, let m = try? await ModelLibrary.shared.model(path) else { return }
        props[idle] = Prop(model: m)
        syncProps()
    }

    private func syncProps() {
        for (idle, p) in props {
            let on = mood.clip.name == idle.rawValue
            if on && p.node.parent == nil { turntable.addChildNode(p.node); p.action.reset().play() }
            if !on && p.node.parent != nil { p.action.stop(); p.node.removeFromParentNode() }
        }
    }

    private func stepProps() {
        for p in props.values where p.node.parent != nil {
            p.action.time = mood.time   // same length as the duck clip: stay in step
            p.mixer.apply()
        }
    }

    // MARK: keyboard (Typing)

    private final class Keyboard {
        let node: SCNNode
        let mixer: AnimationMixer
        let action: AnimationAction
        var keys: [(node: SCNNode, material: SCNMaterial, restY: Float, glow: Float)] = []
        static let keyColor = UIColor(hex: "#fbf7f3"), tint = UIColor(hex: "#4da3ff")

        init(model: GLTFModel) {
            node = model.instantiate()
            node.setLightCategory(DuckStage.duckCategory)
            mixer = AnimationMixer(root: node)
            action = mixer.action(model.clips.values.first ?? AnimationClip(name: "Typing", duration: 1, tracks: []))
            action.play()
            node.enumerateHierarchy { n, _ in
                if let name = n.name, name.hasPrefix("Key_"), let m = n.geometry?.firstMaterial {
                    keys.append((n, m, n.simdPosition.y, 0))
                }
            }
        }

        /// Keys follow the duck's typing; pressed keys get a soft blue tint that fades after release.
        func step(dt: Float, time: Float) {
            guard node.parent != nil else { return }
            action.time = time
            mixer.apply()
            for i in keys.indices {
                let pressed = clamp((keys[i].restY - keys[i].node.simdPosition.y) / 0.043, 0, 1)
                keys[i].glow = max(pressed, keys[i].glow * pow(0.012, dt))
                let g = CGFloat(keys[i].glow)
                keys[i].material.diffuse.contents = Keyboard.keyColor.mixed(with: Keyboard.tint, 0.5 * g)
                keys[i].material.emission.contents = Keyboard.tint.withAlphaComponent(1).scaled(0.4 * g)
            }
        }
    }

    private func syncKeyboard() {
        guard let kb = keyboard else { return }
        let typing = mood.clip.name.hasPrefix(DuckClip.typing)
        if typing && kb.node.parent == nil { turntable.addChildNode(kb.node) }
        if !typing && kb.node.parent != nil { kb.node.removeFromParentNode() }
    }

    // MARK: Snowman on a skin
    // The snowman is the same on every skin: while the duck is a snowman, the skin is hidden and a plain duck copy,
    // running the same Snowman clip in step, shows the snowman instead; when the snow comes off, the skin is back.

    private final class SnowDuck {
        let node: SCNNode
        let mixer: AnimationMixer
        let action: AnimationAction
        let body: SCNNode?
        init(model: GLTFModel) {
            node = model.instantiate()
            node.setLightCategory(DuckStage.duckCategory)
            mixer = AnimationMixer(root: node)
            action = mixer.action(model.clips[DuckIdle.snowman.rawValue] ?? AnimationClip(name: "Snowman", duration: 1, tracks: []))
            action.play()
            body = node.childNode(withName: "Snowman_Body", recursively: true)
        }
    }

    private func stepSnowSkin() {
        let snowing = skin != .default && mood.clip.name == DuckIdle.snowman.rawValue
        guard snowing else {
            if let s = snow, s.node.parent != nil { s.node.removeFromParentNode() }
            model.isHidden = false
            return
        }
        if snow == nil { snow = SnowDuck(model: duckModel) }
        guard let s = snow else { return }
        if s.node.parent == nil { turntable.addChildNode(s.node) }
        s.action.time = mood.time
        s.mixer.apply()
        let isSnowman = (s.body?.simdScale.x ?? 0) > 0.02
        s.node.isHidden = !isSnowman
        model.isHidden = isSnowman
    }

    // MARK: skin extras on the head
    // Some clips (Workout: puffed cheeks) scale Head_Mesh. A skin's extras on the head (Sister's blush and whiskers,
    // the bow, horns...) are separate nodes under Head, so they would sink into the bigger head: scale them with it.

    private final class HeadExtras {
        let mesh: SCNNode
        var extras: [(node: SCNNode, p: simd_float3, s: simd_float3)] = []
        var scaled = false
        init?(root: SCNNode, mixer: AnimationMixer) {
            guard let head = root.childNode(withName: "Head", recursively: true),
                  let mesh = root.childNode(withName: "Head_Mesh", recursively: true) else { return nil }
            self.mesh = mesh
            for c in head.childNodes {
                if let n = c.name, n.hasPrefix("Skin_"), let r = mixer.restPose(n) { extras.append((c, r.p, r.s)) }
            }
            if extras.isEmpty { return nil }
        }
        func fit() {
            let k = mesh.simdScale
            let on = simd_reduce_add(simd_abs(k - 1)) > 1e-4
            if !on && !scaled { return }   // untouched when the head isn't scaled, so skin effects work as before
            scaled = on
            for e in extras { e.node.simdPosition = e.p * k; e.node.simdScale = e.s * k }
        }
    }
}

extension UIColor {
    func mixed(with other: UIColor, _ t: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        other.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return UIColor(red: r1 + (r2 - r1) * t, green: g1 + (g2 - g1) * t, blue: b1 + (b2 - b1) * t, alpha: 1)
    }
    func scaled(_ k: CGFloat) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return UIColor(red: r * k, green: g * k, blue: b * k, alpha: 1)
    }
}
