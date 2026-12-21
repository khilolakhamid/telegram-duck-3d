import SceneKit
import UIKit
import simd

/// The light and camera every duck is shown with (copied from the "Утёнок — скины" viewer):
/// soft room light + one white key light from the upper right, and a faint round shadow under the duck.
enum DuckStage {
    /// Light categories: the duck and the props are lit a little differently
    /// (props as in the "Резиновый утёнок 3D" preview where they were made: stronger key light).
    static let duckCategory = 1 << 1
    static let propCategory = 1 << 2

    static func makeScene(shadowOpacity: CGFloat = 0.08) -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = UIColor.clear
        scene.lightingEnvironment.contents = roomEnvironment
        scene.lightingEnvironment.intensity = 0.6

        let key = SCNNode()
        key.light = SCNLight()
        key.light!.type = .directional
        key.light!.intensity = 1000
        key.light!.categoryBitMask = duckCategory
        key.simdPosition = [2, 4, 3]
        key.simdLook(at: .zero)
        scene.rootNode.addChildNode(key)

        let propKey = SCNNode()
        propKey.light = SCNLight()
        propKey.light!.type = .directional
        propKey.light!.intensity = 1600
        propKey.light!.categoryBitMask = propCategory
        propKey.simdPosition = [2, 4, 3]
        propKey.simdLook(at: .zero)
        scene.rootNode.addChildNode(propKey)

        scene.rootNode.addChildNode(makeShadow(opacity: shadowOpacity))
        return scene
    }

    /// Soft round shadow on the floor under the duck.
    static func makeShadow(radius: CGFloat = 0.55, opacity: CGFloat) -> SCNNode {
        let disc = SCNCylinder(radius: radius, height: 0.0001)
        disc.radialSegmentCount = 48
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = UIColor.black
        m.transparency = opacity
        m.writesToDepthBuffer = false
        disc.materials = [m]
        let node = SCNNode(geometry: disc)
        node.name = "Shadow"
        node.simdPosition = [0, 0.001, 0]
        node.renderingOrder = -1
        return node
    }

    /// The chat camera: duck size fixed, frame from y = -0.25 to 1.9 (room for the dance bounce and the Kiss heart).
    /// `room` > 1 widens the view so snow, snow chunks and the 6 / 7 numbers are never cut off at the edge.
    static func chatCamera(room: Float = 1.8) -> SCNNode {
        let cam = SCNCamera()
        let base: Float = 29.4 * .pi / 180
        cam.fieldOfView = CGFloat(2 * atan(room * tan(base / 2)) * 180 / .pi)
        cam.projectionDirection = .vertical
        cam.zNear = 0.1; cam.zFar = 50
        let node = SCNNode()
        node.camera = cam
        node.simdPosition = [0, 0.925, 4.1]
        node.simdLook(at: [0, 0.825, 0])
        return node
    }

    /// A studio-like environment map (stands in for three.js RoomEnvironment): bright soft ceiling,
    /// light walls with a few white panels, darker floor. Drawn once.
    static let roomEnvironment: UIImage = {
        let size = CGSize(width: 512, height: 256)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let c = ctx.cgContext
            let colors = [UIColor(white: 0.95, alpha: 1).cgColor, UIColor(white: 0.62, alpha: 1).cgColor, UIColor(white: 0.30, alpha: 1).cgColor] as CFArray
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.55, 1])!
            c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            c.setFillColor(UIColor.white.cgColor)
            for x in stride(from: 40.0, to: 512.0, by: 128.0) {
                c.fill(CGRect(x: x, y: 70, width: 46, height: 60))
            }
            c.fill(CGRect(x: 200, y: 4, width: 112, height: 22))
        }
    }()
}

// MARK: - small math helpers (three.js conventions)

extension simd_quatf {
    /// Euler angles in three.js "XYZ" order.
    init(eulerXYZ e: simd_float3) {
        let qx = simd_quatf(angle: e.x, axis: [1, 0, 0])
        let qy = simd_quatf(angle: e.y, axis: [0, 1, 0])
        let qz = simd_quatf(angle: e.z, axis: [0, 0, 1])
        self = qx * qy * qz
    }

    /// Back to three.js "XYZ" Euler angles.
    var eulerXYZ: simd_float3 {
        let m = simd_float3x3(self)
        let m13 = m[2][0], m11 = m[0][0], m12 = m[1][0], m22 = m[1][1], m23 = m[2][1], m32 = m[1][2], m33 = m[2][2]
        let y = asin(max(-1, min(1, m13)))
        if abs(m13) < 0.9999999 {
            return [atan2(-m23, m33), y, atan2(-m12, m11)]
        }
        return [atan2(m32, m22), y, 0]
    }
}

extension SCNNode {
    /// Sets which lights reach this node and everything under it.
    func setLightCategory(_ mask: Int) {
        enumerateHierarchy { n, _ in n.categoryBitMask = mask }
    }
}

func clamp<T: Comparable>(_ v: T, _ lo: T, _ hi: T) -> T { min(hi, max(lo, v)) }

/// Ease-in-out (cubic), the duck's slow turn back.
func easeInOut(_ x: Float) -> Float { x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2 }
