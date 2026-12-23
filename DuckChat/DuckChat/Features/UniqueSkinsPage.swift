import SwiftUI
import SceneKit

/// Unique Skins page: a big duck slowly turning left and right (it never shows its back), and the skin changes
/// three times per swing — on the left, in the middle and on the right — strictly in order.
/// The skin files are big, so they are loaded only once this page is shown.
@MainActor
final class SkinShowcaseController: ObservableObject {
    static let swing: Float = 0.75          // rad each way from facing us
    static let halfSwing: Float = 1.1       // s from one side to the other

    let canvas: SceneCanvasModel
    private var rigs: [DuckRig?] = Array(repeating: nil, count: DuckSkin.showcase.count)
    private let stage = SCNNode()
    private var t: Float = 0, step = 0, index = 0, pop: Float = 1
    private var loading = false

    init() {
        let cam = SCNCamera()
        cam.fieldOfView = 25; cam.zNear = 0.1; cam.zFar = 50
        let camNode = SCNNode(); camNode.camera = cam
        camNode.simdPosition = [0, 0.62, 3.9]
        camNode.simdLook(at: [0, 0.58, 0])
        let scene = DuckStage.makeScene(shadowOpacity: 0)   // no shadow on the gradient
        canvas = SceneCanvasModel(scene: scene, camera: camNode)
        scene.rootNode.addChildNode(stage)
        canvas.isPaused = true
        canvas.onFrame = { [weak self] dt in self?.frame(dt) }
    }

    func setActive(_ active: Bool) {
        canvas.isPaused = !active
        guard active else { return }
        t = 0; step = 0; index = 0; pop = 0
        show(0)
        if !loading { loading = true; Task { await loadAll() } }
    }

    /// One skin at a time, so nothing stutters while they load.
    private func loadAll() async {
        for (i, skin) in DuckSkin.showcase.enumerated() where rigs[i] == nil {
            guard let r = try? await DuckRig.make(skin: skin, idle: .lookAround, defaultTurn: 0, withKeyboard: false) else { continue }
            r.isAnimated = false        // no dance: the duck keeps its rest pose, only the skin changes
            r.turntable.isHidden = i != index
            stage.addChildNode(r.turntable)
            rigs[i] = r
        }
    }

    private func show(_ i: Int) {
        for (k, r) in rigs.enumerated() { r?.turntable.isHidden = k != i }
    }

    private func frame(_ dt: Float) {
        t += min(dt, 0.05)
        // eased swing: looks one way ... the other way, face always towards us
        let ph = t / Self.halfSwing
        stage.simdOrientation = simd_quatf(angle: -Self.swing * cos(.pi * ph), axis: [0, 1, 0])
        let s = Int(floor(ph * 2))                       // a new skin on the left, in the middle and on the right
        let next = (index + 1) % rigs.count
        if s != step, rigs[next] != nil {                // strictly in order; waits if the next one is still loading
            step = s; index = next; pop = 0
            show(index)
        }
        pop = min(1, pop + dt * 6)
        let k = 0.92 + 0.08 * (1 - pow(1 - pop, 3))
        stage.simdScale = [k, k, k]
        rigs[index]?.update(dt: dt)
    }
}

struct UniqueSkinsPage: View {
    var isActive: Bool
    @StateObject private var show = SkinShowcaseController()

    var body: some View {
        SceneCanvas(model: show.canvas)
            .frame(width: FeaturePopup.cardWidth, height: FeaturePopup.artHeight)
            .allowsHitTesting(false)
            .onChange(of: isActive, initial: true) { _, a in show.setActive(a) }
    }
}
