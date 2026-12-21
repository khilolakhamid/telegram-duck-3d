import Foundation
import SceneKit
import simd
import GLTFKit2

/// A glTF animation read into plain keyframe tracks, addressed by node name.
///
/// The duck's clips (models/duck.glb) are played on every skin: each skin .glb has the same node names,
/// so a clip simply looks its nodes up by name in whatever model it is driving (same idea as three.js).
struct AnimationClip {
    enum Path { case translation, rotation, scale }
    enum Interpolation { case linear, step, cubic }

    struct Track {
        let node: String
        let path: Path
        let interpolation: Interpolation
        let times: [Float]
        /// translation / scale: 3 floats per key; rotation: 4 (x, y, z, w). Cubic: in-tangent, value, out-tangent per key.
        let values: [Float]
    }

    let name: String
    let duration: Float
    let tracks: [Track]

    init(name: String, duration: Float, tracks: [Track]) {
        self.name = name; self.duration = duration; self.tracks = tracks
    }

    init(animation: GLTFAnimation, fallbackName: String) {
        var tracks: [Track] = []
        var start = Float.greatestFiniteMagnitude, end: Float = 0
        for channel in animation.channels {
            guard let node = channel.target.node?.name else { continue }
            let path: Path
            switch channel.target.path {
            case "translation": path = .translation
            case "rotation": path = .rotation
            case "scale": path = .scale
            default: continue   // morph weights / pointers are not used by the duck
            }
            let times = AnimationClip.floats(channel.sampler.input)
            let values = AnimationClip.floats(channel.sampler.output)
            guard !times.isEmpty else { continue }
            start = min(start, times.first!); end = max(end, times.last!)
            let interp: Interpolation
            switch channel.sampler.interpolationMode {
            case .step: interp = .step
            case .cubic: interp = .cubic
            default: interp = .linear
            }
            tracks.append(Track(node: node, path: path, interpolation: interp, times: times, values: values))
        }
        // like GLTFKit2 / three.js: a clip that starts later than 0 is moved to start at 0
        if start.isFinite && start > 0 {
            tracks = tracks.map { Track(node: $0.node, path: $0.path, interpolation: $0.interpolation,
                                        times: $0.times.map { $0 - start }, values: $0.values) }
            end -= start
        }
        self.name = animation.name ?? fallbackName
        self.duration = max(end, 1e-3)
        self.tracks = tracks
    }

    /// A part of the clip as its own clip (e.g. the end of Typing, when the duck straightens up).
    func subclip(_ newName: String, from a: Float, to b: Float) -> AnimationClip {
        let out = tracks.map { t -> Track in
            let n = t.path == .rotation ? 4 : 3
            var times: [Float] = [], values: [Float] = []
            for k in [a] + t.times.filter({ $0 > a && $0 < b }) + [b] {
                times.append(k - a)
                values.append(contentsOf: AnimationClip.sample(t, at: k, components: n))
            }
            return Track(node: t.node, path: t.path, interpolation: .linear, times: times, values: values)
        }
        return AnimationClip(name: newName, duration: b - a, tracks: out)
    }

    // MARK: sampling

    static func sample(_ t: Track, at time: Float, components n: Int) -> [Float] {
        let times = t.times
        let stride = t.interpolation == .cubic ? 3 * n : n
        let valueOffset = t.interpolation == .cubic ? n : 0
        func key(_ i: Int) -> ArraySlice<Float> {
            let s = i * stride + valueOffset
            return t.values[s..<s + n]
        }
        if time <= times[0] || times.count == 1 { return Array(key(0)) }
        if time >= times[times.count - 1] { return Array(key(times.count - 1)) }
        // binary search for the segment
        var lo = 0, hi = times.count - 1
        while hi - lo > 1 { let m = (lo + hi) / 2; if times[m] <= time { lo = m } else { hi = m } }
        let t0 = times[lo], t1 = times[hi], u = (time - t0) / max(t1 - t0, 1e-6)
        if t.interpolation == .step { return Array(key(lo)) }
        let a = Array(key(lo)), b = Array(key(hi))
        if t.interpolation == .cubic {
            let dt = t1 - t0
            let outT = Array(t.values[(lo * stride + 2 * n)..<(lo * stride + 3 * n)])
            let inT = Array(t.values[(hi * stride)..<(hi * stride + n)])
            let u2 = u * u, u3 = u2 * u
            let h00 = 2 * u3 - 3 * u2 + 1, h10 = u3 - 2 * u2 + u, h01 = -2 * u3 + 3 * u2, h11 = u3 - u2
            var r = (0..<n).map { i in h00 * a[i] + h10 * dt * outT[i] + h01 * b[i] + h11 * dt * inT[i] }
            if t.path == .rotation { r = normalize4(r) }
            return r
        }
        if t.path == .rotation {
            let qa = simd_quatf(ix: a[0], iy: a[1], iz: a[2], r: a[3])
            var qb = simd_quatf(ix: b[0], iy: b[1], iz: b[2], r: b[3])
            if simd_dot(qa.vector, qb.vector) < 0 { qb = simd_quatf(vector: -qb.vector) }
            let q = simd_slerp(qa, qb, u)
            return [q.imag.x, q.imag.y, q.imag.z, q.real]
        }
        return (0..<n).map { a[$0] + (b[$0] - a[$0]) * u }
    }

    private static func normalize4(_ v: [Float]) -> [Float] {
        let l = max(1e-6, sqrt(v.reduce(0) { $0 + $1 * $1 }))
        return v.map { $0 / l }
    }

    /// Reads any accessor as plain floats (handles strides and normalized integer types).
    static func floats(_ accessor: GLTFAccessor) -> [Float] {
        let packed = GLTFPackedDataForAccessor(accessor)
        let data = GLTFTransformPackedDataToFloat(packed, accessor)
        return data.withUnsafeBytes { raw in Array(raw.bindMemory(to: Float.self)) }
    }
}
