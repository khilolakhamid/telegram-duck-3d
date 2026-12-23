import SwiftUI
import Combine
import SceneKit

/// Places and sizes of the ducks on the chat screen (Figma points).
enum DuckLayout {
    static let size = CGSize(width: 128, height: 130)   // touch area
    static let room: CGFloat = 1.8                        // the 3D view is bigger and centred on it, so snow / numbers are never cut
    static let top: CGFloat = 490
    static let chloeLeft: CGFloat = -7
    static let ourLeft: CGFloat = 281
    static let safeTop: CGFloat = 112        // below the header buttons
    static let safeBottom: CGFloat = 800     // above the composer
    static let bottomPad: CGFloat = 15       // empty strip under the feet (shadow room)
    static let side: CGFloat = 14            // the duck may stick out a little past the edge
    /// Turned slightly towards the chat: the left duck to the right, the right one to the left.
    static let leftTurn: Float = 0.35
    static let rightTurn: Float = -0.35
}

/// Chloe's duck on the left: tap = Quack (and opens the duck sheet), press and hold = Pet,
/// hold and move = pick it up and drag it (it dances), swipe = turn it (it turns back when let go).
/// After a drag it glides to the nearer screen edge, keeping its height.
@MainActor
final class ChatDuckController: ObservableObject {
    let canvas = SceneCanvasModel(camera: DuckStage.chatCamera(room: Float(DuckLayout.room)))
    @Published private(set) var rig: DuckRig?
    private var bag = Set<AnyCancellable>()

    func load(skin: DuckSkin, idle: DuckIdle, turn: Float, commands: PassthroughSubject<DuckCommand, Never>) async {
        guard rig == nil, let r = try? await DuckRig.make(skin: skin, idle: idle, defaultTurn: turn) else { return }
        canvas.scene.rootNode.addChildNode(r.turntable)
        canvas.onFrame = { [weak r] dt in r?.update(dt: dt) }
        rig = r
        commands.sink { [weak r] c in
            switch c {
            case .react(let x): r?.react(x)
            case .startTyping: r?.startTyping()
            case .stopTyping: r?.stopTyping()
            }
        }.store(in: &bag)
    }
}

struct ChatDuckView: View {
    @EnvironmentObject private var state: DuckChatState
    @StateObject private var duck = ChatDuckController()
    var onTap: () -> Void

    @State private var origin = CGPoint(x: DuckLayout.chloeLeft, y: DuckLayout.top)
    @State private var dragOffset: CGSize = .zero
    @State private var gesture = DuckGestureTracker()

    var body: some View {
        SceneCanvas(model: duck.canvas)
            .frame(width: DuckLayout.size.width * DuckLayout.room, height: DuckLayout.size.height * DuckLayout.room)
            .allowsHitTesting(false)
            .frame(width: DuckLayout.size.width, height: DuckLayout.size.height)
            .contentShape(Rectangle())
            .scaleEffect(gesture.isDragging ? 1.08 : 1)
            .animation(.easeOut(duration: 0.18), value: gesture.isDragging)
            .position(x: origin.x + dragOffset.width + DuckLayout.size.width / 2, y: origin.y + dragOffset.height + DuckLayout.size.height / 2)
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("screen"))
                .onChanged { v in handleChange(v) }
                .onEnded { v in handleEnd(v) })
            .accessibilityLabel("Duck: tap to quack, hold to pet, drag to move")
            .task { await duck.load(skin: state.chloeSkin, idle: state.chloeIdle, turn: DuckLayout.leftTurn, commands: state.chloeDuck) }
            .onChange(of: state.chloeSkin) { _, s in Task { try? await duck.rig?.setSkin(s) } }
            .onChange(of: state.chloeIdle) { _, i in Task { await duck.rig?.setIdle(i) } }
            .zIndex(gesture.isDragging ? 6 : 5)
    }

    private func handleChange(_ v: DragGesture.Value) {
        guard let rig = duck.rig else { return }
        switch gesture.changed(v) {
        case .began:
            gesture.holdTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled, gesture.phase == .pressing else { return }
                gesture.phase = .petting
                rig.startPet()
            }
        case .swipe(let dx): rig.turn(by: Float(dx) * 0.02)
        case .startDrag: rig.startDrag(); fallthrough
        case .drag:
            let w = DuckLayout.size.width, h = DuckLayout.size.height
            let x = clamp(origin.x + v.translation.width, -DuckLayout.side, 402 - w + DuckLayout.side)
            let y = clamp(origin.y + v.translation.height, DuckLayout.safeTop, DuckLayout.safeBottom + DuckLayout.bottomPad - h)
            dragOffset = CGSize(width: x - origin.x, height: y - origin.y)
        case .none: break
        }
    }

    private func handleEnd(_ v: DragGesture.Value) {
        guard let rig = duck.rig else { return }
        switch gesture.ended() {
        case .tap: rig.quack(); onTap()
        case .swipe: rig.returnHome()
        case .pet: rig.stopPet()
        case .drag:
            rig.stopDrag()
            origin = CGPoint(x: origin.x + dragOffset.width, y: origin.y + dragOffset.height)
            dragOffset = .zero
            withAnimation(snapAnimation) { origin.x = edgeX(for: origin.x) }
        }
    }
}

/// After a drag the duck glides to the nearer side of the screen and keeps its height, so it never stays over the messages.
func edgeX(for x: CGFloat) -> CGFloat {
    let w = DuckLayout.size.width
    return x + w / 2 < 402 / 2 ? -7 : 402 - w + 7
}

let snapAnimation = Animation.spring(response: 0.5, dampingFraction: 0.62)

/// Tells a tap, a hold, a swipe and a drag apart (the same rules as the web prototype).
struct DuckGestureTracker {
    enum Phase { case idle, pressing, petting, swiping, dragging }
    enum Change { case began, swipe(CGFloat), startDrag, drag, none }
    enum End { case tap, swipe, pet, drag }

    var phase: Phase = .idle
    var holdTask: Task<Void, Never>?
    private var lastX: CGFloat = 0

    var isDragging: Bool { phase == .dragging }

    mutating func changed(_ v: DragGesture.Value) -> Change {
        let dist = hypot(v.translation.width, v.translation.height)
        switch phase {
        case .idle:
            phase = .pressing; lastX = v.location.x
            return .began
        case .pressing:
            guard dist >= 6 else { return .none }
            holdTask?.cancel()
            phase = .swiping; lastX = v.location.x          // moved before the hold fired: a swipe turns the duck
            return .none
        case .swiping:
            let dx = v.location.x - lastX; lastX = v.location.x
            return .swipe(dx)
        case .petting:
            guard dist >= 6 else { return .none }
            phase = .dragging                               // held, then moved: pick it up
            return .startDrag
        case .dragging:
            return .drag
        }
    }

    mutating func ended() -> End {
        holdTask?.cancel()
        defer { phase = .idle }
        switch phase {
        case .swiping: return .swipe
        case .petting: return .pet
        case .dragging: return .drag
        default: return .tap
        }
    }
}

// MARK: - Our egg (right)

@MainActor
final class EggController: ObservableObject {
    let canvas = SceneCanvasModel(camera: DuckStage.chatCamera(room: Float(DuckLayout.room)))
    @Published private(set) var egg: EggRig?

    func load() async {
        guard egg == nil, let e = try? await EggRig.make() else { return }
        canvas.scene.rootNode.addChildNode(e.turntable)
        canvas.onFrame = { [weak e] dt in e?.update(dt: dt) }
        egg = e
    }
}

/// Our own one, on the right: the egg (first evolution stage). Hidden until "Unlock My Duck".
/// A quick tap opens the egg sheet, a swipe turns it, hold and move drags it; it goes back to the edge.
struct EggView: View {
    @EnvironmentObject private var state: DuckChatState
    @StateObject private var egg = EggController()
    var onTap: () -> Void

    @State private var origin = CGPoint(x: DuckLayout.ourLeft, y: DuckLayout.top)
    @State private var dragOffset: CGSize = .zero
    @State private var gesture = DuckGestureTracker()

    var body: some View {
        SceneCanvas(model: egg.canvas)
            .frame(width: DuckLayout.size.width * DuckLayout.room, height: DuckLayout.size.height * DuckLayout.room)
            .allowsHitTesting(false)
            .frame(width: DuckLayout.size.width, height: DuckLayout.size.height)
            .contentShape(Rectangle())
            .scaleEffect(state.myDuckUnlocked ? (gesture.isDragging ? 1.08 : 1) : 0.2)
            .opacity(state.myDuckUnlocked ? 1 : 0)
            .position(x: origin.x + dragOffset.width + DuckLayout.size.width / 2, y: origin.y + dragOffset.height + DuckLayout.size.height / 2)
            .allowsHitTesting(state.myDuckUnlocked)
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("screen"))
                .onChanged { v in
                    guard let e = egg.egg else { return }
                    switch gesture.changed(v) {
                    case .began:
                        gesture.holdTask = Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(300))
                            if !Task.isCancelled, gesture.phase == .pressing { gesture.phase = .petting }
                        }
                    case .swipe(let dx): e.turn(by: Float(dx) * 0.02)
                    case .startDrag, .drag:
                        let w = DuckLayout.size.width, h = DuckLayout.size.height
                        let x = clamp(origin.x + v.translation.width, -DuckLayout.side, 402 - w + DuckLayout.side)
                        let y = clamp(origin.y + v.translation.height, DuckLayout.safeTop, DuckLayout.safeBottom + DuckLayout.bottomPad - h)
                        dragOffset = CGSize(width: x - origin.x, height: y - origin.y)
                    case .none: break
                    }
                }
                .onEnded { _ in
                    switch gesture.ended() {
                    case .tap: onTap()
                    case .swipe: egg.egg?.returnHome()
                    case .pet: break
                    case .drag:
                        origin = CGPoint(x: origin.x + dragOffset.width, y: origin.y + dragOffset.height)
                        dragOffset = .zero
                        withAnimation(snapAnimation) { origin.x = edgeX(for: origin.x) }
                    }
                })
            .onChange(of: state.myDuckUnlocked) { _, on in egg.canvas.isPaused = !on }   // drawn only while shown
            .onAppear { egg.canvas.isPaused = !state.myDuckUnlocked }
            .task { await egg.load() }
            .zIndex(5)
    }
}
