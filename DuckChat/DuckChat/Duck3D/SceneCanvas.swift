import SwiftUI
import SceneKit
import QuartzCore

/// A transparent SceneKit view with its own scene, camera and frame loop.
/// Whatever owns it puts rigs into `scene` and does its per-frame work in `onFrame`.
@MainActor
final class SceneCanvasModel: ObservableObject {
    let scene: SCNScene
    let camera: SCNNode
    var onFrame: ((Float) -> Void)?
    /// Nothing is drawn or animated while paused (e.g. a feature page that is off screen).
    var isPaused = false { didSet { view?.isPlaying = !isPaused } }

    fileprivate weak var view: SCNView?
    private var link: CADisplayLink?
    private var last: CFTimeInterval = 0

    init(scene: SCNScene = DuckStage.makeScene(), camera: SCNNode = DuckStage.chatCamera()) {
        self.scene = scene
        self.camera = camera
        scene.rootNode.addChildNode(camera)
    }

    fileprivate func attach(_ v: SCNView) {
        view = v
        guard link == nil else { return }
        let l = CADisplayLink(target: Ticker(self), selector: #selector(Ticker.tick(_:)))
        l.add(to: .main, forMode: .common)
        link = l
    }

    deinit { link?.invalidate() }

    fileprivate func tick(_ link: CADisplayLink) {
        let now = link.timestamp
        let dt = last == 0 ? 1.0 / 60 : min(0.05, now - last)
        last = now
        guard !isPaused else { return }
        onFrame?(Float(dt))
    }

    /// CADisplayLink keeps a strong reference to its target; this breaks the cycle.
    private final class Ticker: NSObject {
        weak var owner: SceneCanvasModel?
        init(_ o: SceneCanvasModel) { owner = o }
        @objc func tick(_ l: CADisplayLink) { MainActor.assumeIsolated { owner?.tick(l) } }
    }
}

struct SceneCanvas: UIViewRepresentable {
    @ObservedObject var model: SceneCanvasModel

    func makeUIView(context: Context) -> SCNView {
        let v = SCNView(frame: .zero, options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue])
        v.backgroundColor = .clear
        v.scene = model.scene
        v.pointOfView = model.camera
        v.antialiasingMode = .multisampling4X
        v.rendersContinuously = true
        v.isPlaying = !model.isPaused
        v.isUserInteractionEnabled = false   // gestures are handled in SwiftUI
        model.attach(v)
        return v
    }

    func updateUIView(_ v: SCNView, context: Context) {
        v.isPlaying = !model.isPaused
    }

    static func dismantleUIView(_ v: SCNView, coordinator: ()) {
        v.isPlaying = false
    }
}
