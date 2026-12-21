import SwiftUI
import SceneKit

/// Animations page: the default animations (Workout, 6 7, Snowman) on a wheel — an arc of a big circle whose
/// centre is off to the left. The duck in front is the biggest; all of them rock gently side to side.
/// The wheel turns by itself every 1.9 s; a vertical drag spins it (a horizontal one still swipes the pages).
@MainActor
final class AnimationWheelController: ObservableObject {
    static let radius: CGFloat = 260, centerX: CGFloat = -60, centerY: CGFloat = 198
    static let step: Double = 38 * .pi / 180
    static let size: CGFloat = 150
    static let autoTurn: Double = 1.9

    struct Item { let idle: DuckIdle; let canvas: SceneCanvasModel; let rock = SCNNode(); var rig: DuckRig? }
    @Published private(set) var items: [Item]
    /// Wheel position in steps (fractional while turning).
    @Published var rotation: Double = 0
    private var tween: (from: Double, to: Double, t: Double, duration: Double)?
    private var idleTime: Double = 0
    private var life: Double = 0
    var dragging = false
    private var dragFrom: Double = 0

    init() {
        items = DuckIdle.wheel.map { idle in
            let cam = DuckStage.chatCamera(room: 1.45)
            let m = SceneCanvasModel(scene: DuckStage.makeScene(shadowOpacity: 0), camera: cam)
            m.isPaused = true
            return Item(idle: idle, canvas: m)
        }
        for i in items.indices { items[i].canvas.scene.rootNode.addChildNode(items[i].rock) }
        // one clock drives the wheel; every canvas steps its own duck
        items[0].canvas.onFrame = { [weak self] dt in self?.tick(Double(dt)) }
        for i in items.indices.dropFirst() {
            items[i].canvas.onFrame = { [weak self] dt in self?.stepDuck(i, dt) }
        }
    }

    func load() async {
        for i in items.indices where items[i].rig == nil {
            guard let r = try? await DuckRig.make(skin: .default, idle: items[i].idle, defaultTurn: 0, withKeyboard: false) else { continue }
            items[i].rock.addChildNode(r.turntable)
            items[i].rig = r
        }
    }

    func setActive(_ a: Bool) { items.indices.forEach { items[$0].canvas.isPaused = !a } }

    private func stepDuck(_ i: Int, _ dt: Float) {
        items[i].rig?.update(dt: dt)
        items[i].rock.simdOrientation = simd_quatf(angle: 0.09 * sin(Float(life) * 2.2 + Float(i) * 1.7), axis: [0, 0, 1])
    }

    private func tick(_ dt: Double) {
        let dt = min(dt, 0.05)
        life += dt
        stepDuck(0, Float(dt))
        if let tw = tween {
            let t = min(1, tw.t + dt / tw.duration)
            let k = t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2
            rotation = tw.from + (tw.to - tw.from) * k
            tween = t >= 1 ? nil : (tw.from, tw.to, t, tw.duration)
        } else if !dragging {
            idleTime += dt
            if idleTime >= Self.autoTurn { idleTime = 0; turn(to: (rotation + 1).rounded(), duration: 0.7) }
        }
    }

    func turn(to target: Double, duration: Double) { tween = (rotation, target, 0, duration); idleTime = 0 }

    func dragChanged(dy: CGFloat) {
        if !dragging { dragging = true; dragFrom = rotation; tween = nil }
        rotation = dragFrom - Double(dy) / 64
    }
    /// A quick flick goes on a little further, then it settles on the nearest duck.
    func dragEnded(velocity: CGFloat) {
        dragging = false
        turn(to: (rotation - Double(velocity) / 64 * 0.35).rounded(), duration: 0.45)
    }

    /// Where item `i` sits on the arc and how big it is.
    func placement(_ i: Int) -> (x: CGFloat, y: CGFloat, scale: CGFloat, z: Double) {
        let n = Double(items.count)
        var rel = Double(i) - rotation
        rel = rel - (rel / n).rounded() * n                 // wraps around: the wheel has no end
        let a = rel * Self.step
        let x = Self.centerX + Self.radius * CGFloat(cos(a))
        let y = Self.centerY + Self.radius * CGFloat(sin(a))
        let front = pow(max(0, cos(a)), 3.2)
        return (x, y, CGFloat(0.55 + 0.45 * front), front)
    }
}

struct AnimationsWheelPage: View {
    var isActive: Bool
    @StateObject private var wheel = AnimationWheelController()

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(wheel.items.enumerated()), id: \.offset) { i, item in
                let p = wheel.placement(i)
                SceneCanvas(model: item.canvas)
                    .frame(width: AnimationWheelController.size * 1.45, height: AnimationWheelController.size * 1.45)
                    .frame(width: AnimationWheelController.size, height: AnimationWheelController.size)
                    .scaleEffect(p.scale)
                    .position(x: p.x, y: p.y)
                    .zIndex(p.z)
            }
        }
        .frame(width: FeaturePopup.cardWidth, height: FeaturePopup.artHeight, alignment: .topLeading)
        .contentShape(Rectangle())
        .simultaneousGesture(DragGesture(minimumDistance: 8)
            .onChanged { v in
                guard abs(v.translation.height) > abs(v.translation.width) || wheel.dragging else { return }
                wheel.dragChanged(dy: v.translation.height)
            }
            .onEnded { v in
                guard wheel.dragging else { return }
                wheel.dragEnded(velocity: v.predictedEndTranslation.height - v.translation.height)
            })
        .task { await wheel.load() }
        .onChange(of: isActive, initial: true) { _, a in wheel.setActive(a) }
    }
}
