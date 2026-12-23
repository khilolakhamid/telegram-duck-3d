import SwiftUI
import SceneKit

/// The chosen duck inside the duck sheet: opens facing us and still, then slowly turns (about 25 s a turn).
/// Swipe to spin it and roll it up / down (it rolls back upright and eases back into the slow turn),
/// tap = Quack, press and hold = Pet.
@MainActor
final class SheetDuckController: ObservableObject {
    static let spinSpeed: Float = 0.25     // rad/s
    static let pauseOnOpen: Float = 1.2    // s, stays still facing us first
    static let tiltRange: ClosedRange<Float> = -0.6...0.6

    let canvas: SceneCanvasModel
    private let tilt = SCNNode(), spin = SCNNode()
    private(set) var rig: DuckRig?
    private var speed: Float = 0, pause: Float = 0
    var held = false
    private var tiltTween: (from: Float, t: Float, duration: Float)?
    private let pivot: Float = 0.6

    init() {
        let cam = SCNCamera()
        cam.fieldOfView = 25; cam.zNear = 0.1; cam.zFar = 50
        let camNode = SCNNode(); camNode.camera = cam
        camNode.simdPosition = [0, 0.6, 4.3]
        camNode.simdLook(at: [0, 0.6, 0])
        canvas = SceneCanvasModel(scene: DuckStage.makeScene(shadowOpacity: 0.06), camera: camNode)
        // tilt (up/down, around the duck's middle) → spin (left/right) → duck
        tilt.simdPosition = [0, pivot, 0]
        spin.simdPosition = [0, -pivot, 0]
        canvas.scene.rootNode.addChildNode(tilt)
        tilt.addChildNode(spin)
        canvas.isPaused = true
        canvas.onFrame = { [weak self] dt in self?.step(dt) }
    }

    func show(skin: DuckSkin) async {
        if rig?.skin != skin {
            rig?.turntable.removeFromParentNode()
            guard let r = try? await DuckRig.make(skin: skin, idle: .lookAround, defaultTurn: 0, withKeyboard: false) else { return }
            spin.addChildNode(r.turntable)
            rig = r
        }
        spin.simdOrientation = simd_quatf(angle: 0, axis: [0, 1, 0])
        tilt.simdOrientation = simd_quatf(angle: 0, axis: [1, 0, 0])
        speed = 0; pause = Self.pauseOnOpen; tiltTween = nil
        canvas.isPaused = false
    }

    func hide() { canvas.isPaused = true }

    func drag(dx: Float, dy: Float, velocity: Float) {
        spin.simdOrientation = simd_quatf(angle: dx * 0.02, axis: [0, 1, 0]) * spin.simdOrientation
        let x = currentTilt + dy * 0.012
        tilt.simdOrientation = simd_quatf(angle: clamp(x, Self.tiltRange.lowerBound, Self.tiltRange.upperBound), axis: [1, 0, 0])
        tiltTween = nil
        speed = velocity; held = true
    }

    /// Let go: keeps the left/right swing, then eases back to the slow turn; rolls back upright.
    func release(velocity: Float) {
        held = false
        speed = clamp(velocity, -8, 8); pause = 0
        let a = currentTilt
        tiltTween = (a, 0, 0.9 + 0.6 * abs(a) / .pi)
    }

    private var currentTilt: Float { tilt.simdOrientation.angle * (tilt.simdOrientation.axis.x < 0 ? -1 : 1) }

    private func step(_ dt: Float) {
        rig?.update(dt: dt)
        guard !held else { return }
        if pause > 0 { pause -= dt }
        let target = pause > 0 ? 0 : Self.spinSpeed
        speed += (target - speed) * min(1, dt * 1.2)    // eases in / back to the default slow turn
        spin.simdOrientation = simd_quatf(angle: speed * dt, axis: [0, 1, 0]) * spin.simdOrientation
        if let tw = tiltTween {
            let t = min(1, tw.t + dt / tw.duration)
            tiltTween = t >= 1 ? nil : (tw.from, t, tw.duration)
            tilt.simdOrientation = simd_quatf(angle: tw.from * (1 - easeInOut(t)), axis: [1, 0, 0])
        }
    }
}

struct SheetDuckView: View {
    @EnvironmentObject private var state: DuckChatState
    @StateObject private var duck = SheetDuckController()
    @State private var gesture = DuckGestureTracker()
    @State private var last: (x: CGFloat, y: CGFloat, t: Date)?
    @State private var velocity: Float = 0

    var body: some View {
        SceneCanvas(model: duck.canvas)
            .allowsHitTesting(false)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { v in
                    switch gesture.changed(v) {
                    case .began:
                        last = (v.location.x, v.location.y, v.time)
                        gesture.holdTask = Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(300))
                            if !Task.isCancelled, gesture.phase == .pressing { gesture.phase = .petting; duck.rig?.startPet() }
                        }
                    case .swipe, .startDrag, .drag:
                        guard gesture.phase == .swiping, let l = last else { return }
                        let dx = Float(v.location.x - l.x), dy = Float(v.location.y - l.y)
                        let dt = Float(max(0.001, v.time.timeIntervalSince(l.t)))
                        velocity = velocity * 0.6 + (dx * 0.02 / dt) * 0.4   // rad/s, smoothed
                        duck.drag(dx: dx, dy: dy, velocity: 0)
                        last = (v.location.x, v.location.y, v.time)
                    case .none: break
                    }
                }
                .onEnded { _ in
                    switch gesture.ended() {
                    case .tap: duck.rig?.quack()
                    case .pet: duck.rig?.stopPet()
                    case .swipe: duck.release(velocity: velocity)
                    case .drag: duck.rig?.stopPet()
                    }
                    velocity = 0; last = nil
                })
            .onChange(of: state.duckSheetOpen) { _, open in
                if open { Task { await duck.show(skin: state.chloeSkin) } }
                else { Task { try? await Task.sleep(for: .milliseconds(600)); duck.hide() } }
            }
    }
}
