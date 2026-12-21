import SceneKit
import UIKit
import simd

/// Runtime effects of some skins (a .glb can't store procedural motion).
/// Swift ports of the modules in khilolakhamid/telegram-duck-3d/skins/*/ *.js.
protocol SkinEffect: AnyObject {
    /// `petWeight`: how much the Pet clip is playing (0...1), used by the tiger's ears.
    func update(dt: Float, petWeight: Float)
}

enum SkinEffects {
    static func make(for skin: DuckSkin, root: SCNNode, model: GLTFModel) -> SkinEffect? {
        switch skin {
        case .tiger: return TigerEars(root: root, extras: model.extras)
        case .froggy: return FroggyLids(root: root, extras: model.extras)
        case .ragDoll: return RagDollPins(root: root, extras: model.extras)
        case .zombie: return ZombieBrain(root: root, extras: model.extras)
        case .dude: return DudePropeller(root: root, extras: model.extras)
        case .sister: return BowGlitter(root: root, extras: model.extras)
        default: return nil
        }
    }
}

private extension Dictionary where Key == String, Value == [String: Any] {
    func dict(_ node: String, _ key: String) -> [String: Any]? { self[node]?[key] as? [String: Any] }
}
private func num(_ v: Any?, _ fallback: Float) -> Float { (v as? NSNumber)?.floatValue ?? fallback }
private func vec(_ v: Any?) -> simd_float3? {
    guard let a = v as? [NSNumber], a.count == 3 else { return nil }
    return [a[0].floatValue, a[1].floatValue, a[2].floatValue]
}

// MARK: Tiger: the ears twitch and wiggle like a kitten's while the duck is petted

final class TigerEars: SkinEffect {
    private struct Ear { let node: SCNNode; let base: simd_float3; let side: Float; let amp: Float; let speed: Float }
    private var ears: [Ear] = []
    private var weight: Float = 0, time: Float = 0

    init?(root: SCNNode, extras: [String: [String: Any]]) {
        for side in ["L", "R"] {
            let name = "Skin_Ear_Tilt_" + side
            guard let n = root.childNode(withName: name, recursively: true) else { continue }
            let w = extras.dict(name, "wiggle") ?? [:]
            let base = vec(w["base"]) ?? n.simdOrientation.eulerXYZ
            ears.append(Ear(node: n, base: base, side: num(w["side"], side == "L" ? 1 : -1), amp: num(w["amp"], 1), speed: num(w["speed"], 1)))
        }
        if ears.isEmpty { return nil }
    }

    func update(dt rawDt: Float, petWeight pet: Float) {
        let dt = min(rawDt, 0.1)
        weight += (pet - weight) * min(1, dt * 5)
        if weight < 0.002 && pet == 0 {
            for e in ears { e.node.simdOrientation = simd_quatf(eulerXYZ: e.base) }
            return
        }
        time += dt
        let rad = Float.pi / 180
        for e in ears {
            let tt = time * e.speed, ph: Float = e.side > 0 ? 0 : 1.9, A = weight * e.amp * rad
            let flick = pow(max(0, sin(tt * 3.1 + ph)), 6)   // a sharp twitch now and then
            let z = 6 * sin(tt * 7 + ph) + 18 * flick
            let x = 6 * sin(tt * 5.3 + ph * 1.3) + 8 * flick
            e.node.simdOrientation = simd_quatf(eulerXYZ: [e.base.x - x * A, e.base.y + e.side * 4 * sin(tt * 6.2 + ph) * A, e.base.z - e.side * z * A])
        }
    }
}

// MARK: Froggy: its own eyelids close whenever the duck's (hidden) eyes blink in a clip

final class FroggyLids: SkinEffect {
    private struct Eye { let src: SCNNode; let up: SCNNode; let low: SCNNode; let restY: Float; let upBase: simd_float3; let lowBase: simd_float3; let gap: Float; let hasLow: Bool }
    private var eyes: [Eye] = []

    init?(root: SCNNode, extras: [String: [String: Any]]) {
        for side in ["L", "R"] {
            guard let eyeRoot = root.childNode(withName: "Skin_Eye_" + side, recursively: true),
                  let up = root.childNode(withName: "Skin_Lid_Upper_" + side, recursively: true),
                  let low = root.childNode(withName: "Skin_Lid_Lower_" + side, recursively: true) else { continue }
            let eyeExtras = extras["Skin_Eye_" + side] ?? [:]
            guard let src = root.childNode(withName: (eyeExtras["blinkEye"] as? String) ?? "Eye_" + side, recursively: true) else { continue }
            let b = extras.dict("Skin_Lid_Upper_" + side, "blink") ?? [:]
            let lb = extras.dict("Skin_Lid_Lower_" + side, "blink") ?? [:]
            var upBase = up.simdOrientation.eulerXYZ; upBase.x = num(b["baseX"], upBase.x)
            var lowBase = low.simdOrientation.eulerXYZ; lowBase.x = num(lb["baseX"], lowBase.x)
            let thetaUp = num(b["thetaUp"], 0), thetaLow = num(b["thetaLow"], 0)
            eyes.append(Eye(src: src, up: up, low: low, restY: num(eyeExtras["restScaleY"], src.simdScale.y == 0 ? 1 : src.simdScale.y),
                            upBase: upBase, lowBase: lowBase, gap: max(0, .pi - thetaUp - thetaLow - 0.05), hasLow: thetaLow > 0))
        }
        if eyes.isEmpty { return nil }
    }

    func update(dt: Float, petWeight: Float) {
        for e in eyes {
            let k = e.src.simdScale.y / e.restY
            let blink = clamp((1 - k) / 0.85, 0, 1)
            var u = e.upBase; u.x += blink * e.gap * (e.hasLow ? 0.72 : 1)
            var l = e.lowBase; l.x -= blink * e.gap * 0.28
            e.up.simdOrientation = simd_quatf(eulerXYZ: u)
            e.low.simdOrientation = simd_quatf(eulerXYZ: l)
        }
    }
}

// MARK: Rag Doll: the push pins take turns pulling out of the fabric and jabbing back in

final class RagDollPins: SkinEffect {
    private struct Pin { let node: SCNNode; let base: simd_float3; let axis: simd_float3 }
    private var pins: [Pin] = []
    private let speed: Float, amp: Float, pause: Float, anim: Bool
    private var t: Float = 0

    init?(root: SCNNode, extras: [String: [String: Any]]) {
        let c = extras.dict("Skin_Pins_Body", "ragPins") ?? [:]
        anim = (c["anim"] as? Bool) ?? true
        speed = num(c["speed"], 100); amp = num(c["amp"], 100); pause = num(c["pause"], 60)
        var found: [(Int, SCNNode)] = []
        root.enumerateHierarchy { n, _ in
            if let name = n.name, name.hasPrefix("Pin_"), let i = Int(name.dropFirst(4)) { found.append((i, n)) }
        }
        pins = found.sorted { $0.0 < $1.0 }.map { (_, n) in
            let axis = vec(extras.dict(n.name ?? "", "pin")?["axis"]) ?? n.simdOrientation.act([0, 1, 0])
            return Pin(node: n, base: n.simdPosition, axis: axis)
        }
        if pins.isEmpty { return nil }
    }

    func update(dt: Float, petWeight: Float) {
        guard anim else { pins.forEach { $0.node.simdPosition = $0.base }; return }
        t += min(dt, 0.1) * speed / 100
        let slot = 1 + pause / 100, tt = fmodf(t, Float(pins.count) * slot)
        for (i, p) in pins.enumerated() {
            let u = tt - Float(i) * slot
            var off: Float = 0
            if u >= 0 && u < 1 {
                let a = p.node.simdScale.x * 1.1 * amp / 100
                if u < 0.45 { let e = u / 0.45; off = a * e * e * (3 - 2 * e) }          // slowly pulls out
                else if u < 0.55 { off = a + (-a * 0.25 - a) * ((u - 0.45) / 0.1) }    // jabs back in, a bit deeper
                else { off = -a * 0.25 * (1 - (u - 0.55) / 0.45) }                      // settles
            }
            p.node.simdPosition = p.base + p.axis * off
        }
    }
}

// MARK: Zombie: the brain floats like in a liquid-filled bowl, lags behind the head's moves, and glows pink

final class ZombieBrain: SkinEffect {
    private let brain: SCNNode, head: SCNNode, host: SCNNode
    private let light = SCNNode()
    private let p0: simd_float3, q0: simd_quatf
    private let U: simd_float3, N: simd_float3, V: simd_float3
    private let c: [String: Float]
    private var t: Float = 0
    private var inited = false
    private var lastP = simd_float3(), lastQ = simd_quatf(), lastV = simd_float3()
    private var r: Float = 0, wr: Float = 0, pt: Float = 0, wp: Float = 0, y: Float = 0, wy: Float = 0

    init?(root: SCNNode, extras: [String: [String: Any]]) {
        guard let host = root.childNode(withName: "Skin_Brain", recursively: true),
              let brain = host.childNode(withName: "Brain", recursively: true),
              let head = host.parent else { return nil }
        self.host = host; self.brain = brain; self.head = head
        let cfg = extras.dict("Skin_Brain", "zombieBrain") ?? [:]
        var c: [String: Float] = [:]
        for k in ["roll", "pitch", "bob", "speed", "sens", "stiff", "damp", "glow", "pulse", "height"] { c[k] = num(cfg[k], k == "height" ? 0.2 : 100) }
        self.c = c
        U = vec(cfg["axisU"]) ?? [1, 0, 0]; N = vec(cfg["axisN"]) ?? [0, 1, 0]; V = vec(cfg["axisV"]) ?? [0, 0, -1]
        p0 = brain.simdPosition; q0 = brain.simdOrientation
        let l = SCNLight()
        l.type = .omni
        l.color = UIColor(hex: (cfg["color"] as? String) ?? "#ff0077")
        l.intensity = 0
        l.attenuationEndDistance = 0.7
        l.categoryBitMask = DuckStage.duckCategory
        light.light = l
        light.simdPosition = p0 + N * (c["height"]! * 0.6)
        host.addChildNode(light)
    }

    func update(dt: Float, petWeight: Float) {
        guard dt > 0 else { return }
        t += dt
        let w = t * c["speed"]! / 100
        brain.simdPosition = p0 + N * (c["height"]! * 0.12 * c["bob"]! / 100 * sin(w * 1.1 + 0.7))
        var q = q0
        q = simd_quatf(angle: 0.12 * c["roll"]! / 100 * sin(w * 1.2), axis: V) * q
        q = simd_quatf(angle: 0.08 * c["pitch"]! / 100 * sin(w * 0.8 + 1.9), axis: U) * q

        // inertia: damped springs driven by the head's acceleration and rotation
        if c["sens"]! > 0 {
            let h = min(dt, 1 / 30)
            let hp = head.simdWorldPosition, hq = head.simdWorldOrientation
            if inited {
                let vel = (hp - lastP) / dt
                var acc = (vel - lastV) / dt
                lastV = vel
                acc = hq.inverse.act(acc)
                let dq = lastQ.inverse * hq
                let ang = 2 * acos(min(1, abs(dq.real)))
                var ax = dq.imag
                if simd_length_squared(ax) > 1e-12 { ax = simd_normalize(ax) }
                if dq.real < 0 { ax = -ax }
                let om = ax * (ang / dt), k = c["sens"]! / 100, kS = 30 * c["stiff"]! / 100, cD = 2.2 * c["damp"]! / 100
                let fr = -simd_dot(acc, U) * 0.6 * k - simd_dot(om, V) * 2.6 * k
                let fp = simd_dot(acc, V) * 0.6 * k + simd_dot(om, U) * 2.6 * k
                let fy = -simd_dot(om, N) * 1.6 * k
                func spring(_ x: inout Float, _ v: inout Float, _ f: Float) {
                    v += (f * kS - kS * x - cD * sqrt(kS) * v) * h
                    x = clamp(x + v * h, -0.4, 0.4)
                }
                spring(&r, &wr, fr); spring(&pt, &wp, fp); spring(&y, &wy, fy)
            } else { lastV = .zero; inited = true }
            lastP = hp; lastQ = hq
            q = simd_quatf(angle: r, axis: V) * q
            q = simd_quatf(angle: pt, axis: U) * q
            q = simd_quatf(angle: y, axis: N) * q
        }
        brain.simdOrientation = q

        let g = c["glow"]! / 100 * (0.75 + 0.25 * sin(t * 2.4 * c["pulse"]! / 100))
        brain.geometry?.firstMaterial?.emission.intensity = CGFloat(min(1.6, g * 0.95))
        light.light?.intensity = CGFloat(2.2 * g * 400)   // SceneKit lumens vs three.js units
    }
}

// MARK: Dude: the propeller on the cap slowly spins

final class DudePropeller: SkinEffect {
    private let prop: SCNNode
    private let speed: Float
    init?(root: SCNNode, extras: [String: [String: Any]]) {
        guard let p = root.childNode(withName: "Skin_Propeller", recursively: true) else { return nil }
        prop = p
        speed = num(extras["Skin_Propeller"]?["spin"], 0.7)
    }
    func update(dt: Float, petWeight: Float) {
        prop.simdOrientation = simd_quatf(angle: min(dt, 0.1) * 2.2 * speed, axis: [0, 1, 0]) * prop.simdOrientation
    }
}

// MARK: Sister: the glitter bow twinkles (every flake flashes in its own rhythm and catches the light)

final class BowGlitter: SkinEffect {
    private let host: SCNNode
    private var materials: [SCNMaterial] = []
    private var time: Float = 0

    init?(root: SCNNode, extras: [String: [String: Any]]) {
        var hostNode: SCNNode?, cfg: [String: Any]?
        root.enumerateHierarchy { n, stop in
            if let name = n.name, let g = extras[name]?["skinGlitter"] as? [String: Any] { hostNode = n; cfg = g; stop.pointee = true }
        }
        guard let hostNode, let cfg else { return nil }
        host = hostNode
        let cell = num(cfg["cell"], 0.01), shine = num(cfg["shine"], 1.8), speed = num(cfg["speed"], 1.9)
        host.enumerateHierarchy { n, _ in
            for m in n.geometry?.materials ?? [] {
                m.shaderModifiers = [.fragment: GlitterShader.fragment]
                m.setValue(NSNumber(value: cell), forKey: "gCell")
                m.setValue(NSNumber(value: shine), forKey: "gShine")
                m.setValue(NSNumber(value: speed), forKey: "gSpeed")
                m.setValue(NSNumber(value: 0), forKey: "gTime")
                materials.append(m)
            }
        }
    }

    func update(dt: Float, petWeight: Float) {
        time += dt
        // flake positions are computed in the bow's own space, so they stick to it while it moves
        let inv = simd_inverse(host.simdWorldTransform)
        let value = NSValue(scnMatrix4: SCNMatrix4(inv))
        for m in materials {
            m.setValue(NSNumber(value: time), forKey: "gTime")
            m.setValue(value, forKey: "gInv")
        }
    }
}

enum GlitterShader {
    /// Same flake formula as the baked texture in white-bow.glb (see skins/white-bow/glitter.js).
    static let fragment = """
    #pragma arguments
    float gTime;
    float gCell;
    float gShine;
    float gSpeed;
    float4x4 gInv;
    #pragma declaration
    inline float3 gH(float3 p) {
        p = float3(dot(p, float3(127.1, 311.7, 74.7)), dot(p, float3(269.5, 183.3, 246.1)), dot(p, float3(113.5, 271.9, 124.6)));
        return fract(sin(p) * 43758.5453);
    }
    inline float3 gPal(float r) {
        if (r < .24) return float3(1., .45, .68); if (r < .46) return float3(.95, .30, .56); if (r < .62) return float3(1., .60, .78);
        if (r < .76) return float3(.80, .20, .45); if (r < .88) return float3(1., .72, .85); return float3(.98, .38, .62);
    }
    #pragma body
    float4 worldP = scn_frame.inverseViewTransform * float4(_surface.position, 1.0);
    float3 bowP = (gInv * worldP).xyz;
    float3 q = bowP / gCell, ip = floor(q), fp = fract(q);
    float best = -1.; float3 cid = float3(0.);
    for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
        float3 g = float3(x, y, z), cc = ip + g, o = gH(cc);
        float3 r = g + o - fp; float rad = .55 + .45 * fract(o.x * 7.3); float d = length(r) / rad;
        float layer = fract(o.y * 13.1 + o.z * 5.7);
        if (d < 1. && layer > best) { best = layer; cid = cc; }
    }
    if (best >= 0.) {
        float3 h = gH(cid * 1.37 + 3.1), col = gPal(h.x);
        float tw = pow(.5 + .5 * sin(gTime * gSpeed * (1.5 + 3. * h.y) + h.z * 6.283), 14.);
        float3 fn = normalize(gH(cid + 7.7) - .5);
        float view = pow(max(0., dot(fn, normalize(-_surface.position))), 20.);
        float fl = (tw * .9 + view * 1.6) * gShine * step(.4, h.z + h.x * .3);
        _output.color.rgb += col * fl * .9 + mix(col, float3(1.), .6) * fl * .2;
    }
    """
}

extension UIColor {
    convenience init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        let v = UInt32(s, radix: 16) ?? 0
        self.init(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
}
