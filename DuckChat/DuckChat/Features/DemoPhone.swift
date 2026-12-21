import SwiftUI
import Combine

/// A small phone showing a 402 × 874 screen at 0.6 (feature cards play short scripted "videos" in it).
struct DemoPhone<Screen: View>: View {
    enum Anchor { case bottom, top }
    var anchor: Anchor = .bottom
    @ViewBuilder var screen: () -> Screen

    var body: some View {
        RoundedRectangle(cornerRadius: 42, style: .continuous)
            .fill(Color(hex: 0x0E0E0F))
            .overlay(RoundedRectangle(cornerRadius: 42, style: .continuous).stroke(Color(hex: 0x3A3A3C), lineWidth: 1.5))
            .shadow(color: Color(red: 120 / 255, green: 60 / 255, blue: 0).opacity(0.28), radius: 20, y: 18)
            .overlay(alignment: .topLeading) {
                screen()
                    .frame(width: 402, height: 874)
                    .clipShape(RoundedRectangle(cornerRadius: 56, style: .continuous))
                    .scaleEffect(0.6, anchor: .topLeading)
                    .offset(x: 8, y: 8)
            }
            .frame(width: 257, height: 540)
            // Reactions / Typing Buddy: the bottom of the chat shows (phone ends 84 pt above the art's lower edge);
            // Custom Name: the settings page is at the top, so the top of the phone shows.
            .offset(y: anchor == .bottom ? -84 : 64)
            .frame(width: FeaturePopup.cardWidth, height: FeaturePopup.artHeight, alignment: anchor == .bottom ? .bottom : .top)
            .allowsHitTesting(false)
    }
}

/// A simple iOS status bar for the screens inside the demo phones.
struct DemoStatusBar: View {
    var body: some View {
        HStack {
            Text("9:41").tgFont(17, .semibold).padding(.leading, 51)
            Spacer()
            HStack(spacing: 6) {
                Image(systemName: "cellularbars")
                Image(systemName: "wifi")
                Image(systemName: "battery.100").font(.system(size: 21))
            }
            .font(.system(size: 15, weight: .semibold))
            .padding(.trailing, 34)
        }
        .foregroundStyle(.black)
        .frame(height: 54)
        .padding(.top, 4)
    }
}

/// The chat inside a demo phone: same wallpaper, header, bubbles and composer as the real chat,
/// plus our duck on the right, bigger (1.45×) so you can see what it does.
struct DemoChat: View {
    var messages: [ChatMessage]
    @Binding var draft: String
    @ObservedObject var duck: DemoDuckController

    var body: some View {
        ZStack(alignment: .topLeading) {
            ChatWallpaper().frame(width: 402, height: 874).clipped()
            MessageList(messages: messages)
                .frame(width: 402).frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.top, 116).padding(.bottom, composerReserve)
                .frame(height: 874)
            ChatHeader().frame(width: 402)
            DemoStatusBar().frame(width: 402)
            ComposerView(text: $draft, isDemo: true)
                .frame(width: 402, height: 874, alignment: .bottomLeading)
            SceneCanvas(model: duck.canvas)
                .frame(width: DuckLayout.size.width * DuckLayout.room, height: DuckLayout.size.height * DuckLayout.room)
                .frame(width: DuckLayout.size.width, height: DuckLayout.size.height)
                .scaleEffect(1.45, anchor: UnitPoint(x: 0.6, y: 1))
                .position(x: 262 + DuckLayout.size.width / 2, y: 452 + DuckLayout.size.height / 2)
        }
        .frame(width: 402, height: 874)
    }

    /// The chat moves up as the composer grows (bubbles end 10 pt above it).
    private var composerReserve: CGFloat {
        let lines = max(1, min(5, draft.count / 28 + 1))
        return 28 + 10 + (lines > 1 ? max(82, CGFloat(lines) * 22 + 20) : 42)
    }
}

/// Our yellow duck inside a demo phone.
@MainActor
final class DemoDuckController: ObservableObject {
    let canvas = SceneCanvasModel(camera: DuckStage.chatCamera(room: Float(DuckLayout.room)))
    private(set) var rig: DuckRig?

    init() { canvas.isPaused = true }

    func load() async {
        guard rig == nil, let r = try? await DuckRig.make(skin: .default, idle: .lookAround, defaultTurn: DuckLayout.rightTurn) else { return }
        canvas.scene.rootNode.addChildNode(r.turntable)
        canvas.onFrame = { [weak r] dt in r?.update(dt: dt) }
        rig = r
    }
}

/// Types text into a draft one character at a time.
@MainActor
func typeInto(_ draft: Binding<String>, _ text: String, msPerChar: Int) async {
    for ch in text {
        guard !Task.isCancelled else { return }
        draft.wrappedValue.append(ch)
        try? await Task.sleep(for: .milliseconds(msPerChar))
    }
}

// MARK: - Reactions: Chloe thanks us, we reply with a heart, our duck sends a kiss

struct ReactionsDemoPage: View {
    var isActive: Bool
    @StateObject private var duck = DemoDuckController()
    @State private var messages: [ChatMessage] = []
    @State private var draft = ""

    private let thanks = "Thank you so much for inviting me yesterday! I had such a great time, and it was really nice catching up with you."
    private let reply = "So glad you enjoyed it! ❤️"

    var body: some View {
        DemoPhone { DemoChat(messages: messages, draft: $draft, duck: duck) }
            .task { await duck.load() }
            .task(id: isActive) {
                duck.canvas.isPaused = !isActive
                guard isActive else { return }
                while !Task.isCancelled {
                    messages = [ChatMessage(side: .incoming, text: thanks)]; draft = ""
                    try? await Task.sleep(for: .milliseconds(1400))
                    await typeInto($draft, reply, msPerChar: 55)
                    try? await Task.sleep(for: .milliseconds(600))
                    draft = ""
                    messages.append(ChatMessage(side: .outgoing, text: reply))
                    try? await Task.sleep(for: .milliseconds(250))
                    duck.rig?.react(.kiss)
                    try? await Task.sleep(for: .milliseconds(5200))
                }
            }
    }
}

// MARK: - Typing Buddy: we write a long message about the picnic, our duck types along until we send it

struct TypingBuddyDemoPage: View {
    var isActive: Bool
    @StateObject private var duck = DemoDuckController()
    @State private var messages: [ChatMessage] = []
    @State private var draft = ""

    private let question = "Are we still on for the picnic this Saturday? 🧺"
    private let reply = "Yes! I'll bring sandwiches, strawberries and a big blanket. Can you grab some lemonade? Let's meet by the lake at noon."

    var body: some View {
        DemoPhone { DemoChat(messages: messages, draft: $draft, duck: duck) }
            .task { await duck.load() }
            .task(id: isActive) {
                duck.canvas.isPaused = !isActive
                guard isActive else { return }
                while !Task.isCancelled {
                    messages = [ChatMessage(side: .incoming, text: question)]; draft = ""
                    try? await Task.sleep(for: .milliseconds(1200))
                    duck.rig?.startTyping()
                    await typeInto($draft, reply, msPerChar: 45)
                    try? await Task.sleep(for: .milliseconds(700))
                    draft = ""
                    messages.append(ChatMessage(side: .outgoing, text: reply))
                    duck.rig?.stopTyping()
                    try? await Task.sleep(for: .milliseconds(3500))
                }
            }
    }
}
