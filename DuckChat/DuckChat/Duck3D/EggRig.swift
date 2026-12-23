import SceneKit
import simd

/// The egg (models/egg.glb): the first evolution stage, shown on its own instead of our duck.
/// Plays its Idle clip on repeat (rocking, two little hops per loop). A swipe turns it; let go and it turns back.
@MainActor
final class EggRig {
    let turntable = SCNNode()
    private let mixer: AnimationMixer
    private var turn: Float = 0, target: Float = 0
    private var tween: (from: Float, t: Float, duration: Float)?

    static func make() async throws -> EggRig {
        EggRig(model: try await ModelLibrary.shared.model(ModelPath.egg))
    }

    private init(model: GLTFModel) {
        let node = model.instantiate()
        node.setLightCategory(DuckStage.duckCategory)
        turntable.addChildNode(node)
        mixer = AnimationMixer(root: node)
        if let idle = model.clips["Idle"] ?? model.clips.values.first { mixer.action(idle).play() }
    }

    func turn(by radians: Float) { target += radians; tween = nil }

    func returnHome() {
        var d = fmodf(turn, 2 * .pi)
        if d > .pi { d -= 2 * .pi }
        if d < -.pi { d += 2 * .pi }
        turn = d; target = 0
        tween = (d, 0, 0.9 + 0.6 * abs(d) / .pi)
    }

    func update(dt: Float) {
        mixer.update(Double(dt))
        if let tw = tween {
            let t = min(1, tw.t + dt / tw.duration)
            tween = t >= 1 ? nil : (tw.from, t, tw.duration)
            turn = tw.from * (1 - easeInOut(t))
        } else {
            turn += (target - turn) * min(1, dt * 12)
        }
        turntable.simdOrientation = simd_quatf(angle: turn, axis: [0, 1, 0])
    }
}
