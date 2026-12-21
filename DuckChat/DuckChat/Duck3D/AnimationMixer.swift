import Foundation
import SceneKit
import simd

/// One clip playing on one model (like three.js `AnimationAction`).
final class AnimationAction {
    enum Loop { case `repeat`, once }

    let clip: AnimationClip
    var time: Float = 0
    var timeScale: Float = 1
    var loop: Loop = .repeat
    /// For `.once`: stay on the last frame when done (reactions) or let go of the pose (Quack).
    var clampWhenFinished = false
    var isRunning = false
    var isPaused = false
    private(set) var isFinished = false
    var onFinished: (() -> Void)?

    // weight and fades
    fileprivate var weight: Float = 1
    fileprivate var fade: (from: Float, to: Float, start: Double, duration: Double)?

    init(clip: AnimationClip) { self.clip = clip }

    @discardableResult func reset() -> Self { time = 0; isFinished = false; isPaused = false; fade = nil; weight = 1; return self }
    @discardableResult func play() -> Self { isRunning = true; return self }
    func stop() { isRunning = false; fade = nil; weight = 1; time = 0; isFinished = false }

    var effectiveWeight: Float { isRunning ? weight : 0 }
}

/// Plays clips on a model: cross-fades, one-shot clips, several clips at once (blended like three.js:
/// weights add up, and whatever is left below 1 comes from the rest pose).
final class AnimationMixer {
    let root: SCNNode
    private(set) var actions: [String: AnimationAction] = [:]
    private var nodes: [String: SCNNode] = [:]
    private var rest: [String: (p: simd_float3, q: simd_quatf, s: simd_float3)] = [:]
    private(set) var clock: Double = 0

    init(root: SCNNode, rest: [String: (p: simd_float3, q: simd_quatf, s: simd_float3)]? = nil) {
        self.root = root
        if let rest { self.rest = rest } else { self.rest = AnimationMixer.restPose(of: root) }
    }

    static func restPose(of root: SCNNode) -> [String: (p: simd_float3, q: simd_quatf, s: simd_float3)] {
        var out: [String: (p: simd_float3, q: simd_quatf, s: simd_float3)] = [:]
        root.enumerateHierarchy { n, _ in
            if let name = n.name, out[name] == nil { out[name] = (n.simdPosition, n.simdOrientation, n.simdScale) }
        }
        return out
    }

    func action(_ clip: AnimationClip) -> AnimationAction {
        if let a = actions[clip.name] { return a }
        let a = AnimationAction(clip: clip)
        actions[clip.name] = a
        return a
    }

    func existing(_ name: String) -> AnimationAction? { actions[name] }

    /// Fades `from` out and `to` in over `duration` seconds (to is reset and started by the caller).
    func crossFade(from: AnimationAction?, to: AnimationAction, duration: Double) {
        if let from, from !== to {
            from.fade = (from.effectiveWeight, 0, clock, duration)
        }
        to.weight = 0
        to.fade = (0, 1, clock, duration)
    }

    func stopAll() { actions.values.forEach { $0.stop() } }

    private func node(_ name: String) -> SCNNode? {
        if let n = nodes[name] { return n }
        let n = root.name == name ? root : root.childNode(withName: name, recursively: true)
        if let n { nodes[name] = n }
        return n
    }

    func update(_ dt: Double) {
        clock += dt
        var finished: [AnimationAction] = []
        // 1. times and weights
        for a in actions.values where a.isRunning {
            if let f = a.fade {
                let u = Float(min(1, max(0, (clock - f.start) / max(f.duration, 1e-4))))
                a.weight = f.from + (f.to - f.from) * u
                if u >= 1 {
                    a.fade = nil
                    if f.to == 0 { a.isRunning = false; continue }
                }
            }
            if a.isPaused || a.isFinished { continue }
            a.time += Float(dt) * a.timeScale
            let d = a.clip.duration
            switch a.loop {
            case .repeat:
                if a.time >= d { a.time = fmodf(a.time, d) }
            case .once:
                if a.time >= d {
                    a.time = d
                    a.isFinished = true
                    if !a.clampWhenFinished { a.isRunning = false }
                    finished.append(a)
                }
            }
        }
        apply()
        finished.forEach { $0.onFinished?() }
    }

    /// Writes the blended pose to the nodes.
    func apply() {
        struct Acc { var p = simd_float3(); var pw: Float = 0; var s = simd_float3(); var sw: Float = 0; var q = simd_float4(); var qw: Float = 0 }
        var acc: [String: Acc] = [:]
        for a in actions.values {
            let w = a.effectiveWeight
            guard w > 0.0001 else { continue }
            for t in a.clip.tracks {
                var e = acc[t.node] ?? Acc()
                switch t.path {
                case .translation:
                    let v = AnimationClip.sample(t, at: a.time, components: 3)
                    e.p += simd_float3(v[0], v[1], v[2]) * w; e.pw += w
                case .scale:
                    let v = AnimationClip.sample(t, at: a.time, components: 3)
                    e.s += simd_float3(v[0], v[1], v[2]) * w; e.sw += w
                case .rotation:
                    let v = AnimationClip.sample(t, at: a.time, components: 4)
                    var q = simd_float4(v[0], v[1], v[2], v[3])
                    if e.qw > 0 && simd_dot(e.q, q) < 0 { q = -q }   // same hemisphere before blending
                    e.q += q * w; e.qw += w
                }
                acc[t.node] = e
            }
        }
        for (name, e) in acc {
            guard let n = node(name) else { continue }
            let r = rest[name] ?? (n.simdPosition, n.simdOrientation, n.simdScale)
            if e.pw > 0 { n.simdPosition = e.pw >= 1 ? e.p / e.pw : e.p + r.p * (1 - e.pw) }
            if e.sw > 0 { n.simdScale = e.sw >= 1 ? e.s / e.sw : e.s + r.s * (1 - e.sw) }
            if e.qw > 0 {
                var q = e.q
                if e.qw < 1 {
                    var rq = r.q.vector
                    if simd_dot(rq, q) < 0 { rq = -rq }
                    q += rq * (1 - e.qw)
                }
                n.simdOrientation = simd_quatf(vector: simd_normalize(q))
            }
        }
    }

    /// Puts every node back to its rest pose.
    func restoreRest() {
        for (name, r) in rest {
            guard let n = node(name) else { continue }
            n.simdPosition = r.p; n.simdOrientation = r.q; n.simdScale = r.s
        }
    }

    func restPose(_ name: String) -> (p: simd_float3, q: simd_quatf, s: simd_float3)? { rest[name] }
}
