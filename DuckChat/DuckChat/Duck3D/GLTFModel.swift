import Foundation
import SceneKit
import GLTFKit2

/// One loaded .glb file: its SceneKit node tree, its animation clips, and the `extras` of every node
/// (some skins keep their settings there, e.g. the rag-doll pins or the zombie brain).
///
/// The tree is never shown directly: every place that shows the model takes its own `instantiate()` copy,
/// so the chat duck, the sheet duck and the showcase ducks animate independently.
final class GLTFModel {
    let name: String
    let template: SCNNode
    let clips: [String: AnimationClip]
    let extras: [String: [String: Any]]

    init(url: URL) throws {
        let asset = try GLTFAsset(url: url, options: [:])
        // The scene source renames nodes ("." becomes "_", duplicates get "_1"); clips are read afterwards,
        // so their tracks use exactly the same names as the SceneKit nodes.
        let source = GLTFSCNSceneSource(asset: asset)
        guard let scene = source.defaultScene else { throw ModelError.empty(url.lastPathComponent) }

        let root = SCNNode()
        root.name = url.deletingPathExtension().lastPathComponent
        for child in scene.rootNode.childNodes { root.addChildNode(child) }
        template = root
        name = root.name ?? "model"

        var extras: [String: [String: Any]] = [:]
        for node in asset.nodes {
            if let n = node.name, let e = node.extras as? [String: Any] { extras[n] = e }
        }
        self.extras = extras

        var clips: [String: AnimationClip] = [:]
        for (i, animation) in asset.animations.enumerated() {
            let clip = AnimationClip(animation: animation, fallbackName: "Clip\(i)")
            clips[clip.name] = clip
        }
        self.clips = clips
    }

    /// A copy with its own nodes; geometry is shared, materials are copied so effects never touch other copies.
    func instantiate() -> SCNNode {
        let copy = template.clone()
        copy.enumerateHierarchy { node, _ in
            if let geometry = node.geometry {
                let g = geometry.copy() as! SCNGeometry
                g.materials = geometry.materials.map { $0.copy() as! SCNMaterial }
                node.geometry = g
            }
        }
        return copy
    }

    enum ModelError: Error { case empty(String), missing(String) }
}

/// Loads every model once, in the background, and keeps it for the whole session.
@MainActor
final class ModelLibrary {
    static let shared = ModelLibrary()

    private var cache: [String: GLTFModel] = [:]
    private var pending: [String: Task<GLTFModel, Error>] = [:]

    /// `path` is relative to the app bundle, e.g. "models/duck.glb" or "skins/tiger/tiger.glb".
    func model(_ path: String) async throws -> GLTFModel {
        if let m = cache[path] { return m }
        if let p = pending[path] { return try await p.value }
        let task = Task.detached(priority: .userInitiated) { () throws -> GLTFModel in
            // models/ and skins/ are copied into the app as folders (they come straight from the repo)
            guard let base = Bundle.main.resourceURL else { throw GLTFModel.ModelError.missing(path) }
            let url = base.appendingPathComponent(path)
            guard FileManager.default.fileExists(atPath: url.path) else { throw GLTFModel.ModelError.missing(path) }
            return try GLTFModel(url: url)
        }
        pending[path] = task
        defer { pending[path] = nil }
        let m = try await task.value
        cache[path] = m
        return m
    }

    func loaded(_ path: String) -> GLTFModel? { cache[path] }
}
