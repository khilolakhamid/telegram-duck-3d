import SwiftUI

/// Small four-point stars around the sheet duck (like the Telegram Premium star): born at the duck's outline,
/// they drift outward (wider to the sides), twinkle and fade. Their colours follow the duck's skin.
struct SparklesView: View {
    var palette: [Color]
    var isRunning: Bool

    @State private var system = SparkleSystem()

    var body: some View {
        TimelineView(.animation(paused: !isRunning)) { tl in
            Canvas { ctx, size in
                system.step(to: tl.date.timeIntervalSinceReferenceDate, size: size, palette: palette)
                for p in system.parts {
                    let u = p.t / p.life
                    let fade = min(1, u / 0.12) * pow(1 - u, 0.7)            // pops out, fades while drifting away
                    let tw = 0.55 + 0.45 * sin(p.t * p.tw + p.ph)             // twinkle
                    ctx.opacity = min(1, max(0, fade * tw * 1.5))
                    let s = p.s * (0.75 + 0.25 * tw) * (1 - 0.35 * u)
                    ctx.fill(star(at: CGPoint(x: p.x, y: p.y), size: s), with: .color(palette[p.c % palette.count]))
                }
            }
        }
        .allowsHitTesting(false)
    }

    /// Concave four-point sparkle.
    private func star(at c: CGPoint, size s: CGFloat) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: c.x, y: c.y - s))
        p.addQuadCurve(to: CGPoint(x: c.x + s, y: c.y), control: c)
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y + s), control: c)
        p.addQuadCurve(to: CGPoint(x: c.x - s, y: c.y), control: c)
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y - s), control: c)
        return p
    }

    /// Bright, clear versions of each skin's main colours (white skins get a soft pink so they show on the light sheet).
    static func palette(for skin: DuckSkin) -> [Color] {
        let hex: [UInt32]
        switch skin {
        case .default: hex = [0xF5C542, 0xF2B233, 0xF07A3A]
        case .sister: hex = [0xF3B6CF, 0xE9DDF0, 0xF07FB0]
        case .blackDuck: hex = [0x6E6E78, 0xDB8624, 0x9A9AA6]
        case .froggy: hex = [0x6CC24A, 0x9AD86E, 0xE86A7A]
        case .littleDevil: hex = [0x9B4DE0, 0xC07BF2, 0xF2B233]
        case .ragDoll: hex = [0xE3C3A0, 0xD9645A, 0xB98B62]
        case .tiger: hex = [0xF59B2A, 0xF7C26B, 0x5A4636]
        case .zombie: hex = [0x8FB08A, 0xFF5FA2, 0x6E9A6A]
        case .dude: hex = [0xF5C542, 0x5B8DEF, 0xE5544B]
        }
        return hex.map { Color(hex: $0) }
    }
}

/// The particles themselves (plain data, stepped by time).
final class SparkleSystem {
    struct Part { var x: CGFloat = 0, y: CGFloat = 0, vx: CGFloat = 0, vy: CGFloat = 0, life: Double = 1, t: Double = 0, s: CGFloat = 3, tw: Double = 8, ph: Double = 0, c = 0 }
    private(set) var parts: [Part] = []
    private var last: Double = 0
    private var size: CGSize = .zero
    private let count = 170

    func step(to now: Double, size: CGSize, palette: [Color]) {
        if parts.isEmpty || size != self.size {
            self.size = size
            parts = (0..<count).map { _ in spawn(fresh: true) }
            last = now
        }
        let dt = min(0.05, max(0, now - last)); last = now
        for i in parts.indices {
            parts[i].t += dt
            if parts[i].t > parts[i].life { parts[i] = spawn(fresh: false) }
            parts[i].x += parts[i].vx * dt
            parts[i].y += parts[i].vy * dt
        }
    }

    /// Each sparkle is born at the edge of the duck and travels outward, fading as it goes.
    private func spawn(fresh: Bool) -> Part {
        func rnd(_ a: Double, _ b: Double) -> Double { .random(in: a..<b) }
        var p = Part()
        let a = rnd(0, .pi * 2), cx = size.width / 2, cy = size.height * 0.5, rx: CGFloat = 62, ry: CGFloat = 58
        let k = CGFloat(rnd(0.55, 1.05))
        p.x = cx + cos(a) * rx * k
        p.y = cy + sin(a) * ry * k
        let sp = CGFloat(rnd(18, 46))
        p.vx = cos(a) * sp * 1.35; p.vy = sin(a) * sp * 0.75     // wider to the sides
        p.life = rnd(2.8, 5)
        if fresh { let t0 = rnd(0, p.life); p.t = t0; p.x += p.vx * t0; p.y += p.vy * t0 }
        p.s = CGFloat(rnd(2.5, 6.4)); p.tw = rnd(6, 10); p.ph = rnd(0, 6.3)
        p.c = Int.random(in: 0..<3)
        return p
    }
}
