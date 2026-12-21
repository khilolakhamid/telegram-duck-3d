import SwiftUI
import Combine

/// The chat with Chloe: wallpaper, messages, header, composer, Chloe's duck (left) and our egg (right),
/// plus everything that opens from them (duck sheet, feature cards, egg sheet).
struct ChatScreen: View {
    @EnvironmentObject private var state: DuckChatState
    @State private var composerHeight: CGFloat = 70
    @StateObject private var keyboard = KeyboardObserver()

    private let sheetEase = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.5)

    var body: some View {
        DesignCanvas {
            ZStack(alignment: .topLeading) {
                Color.black
                chat
                    // the chat recedes when the duck sheet opens, like an iOS sheet stack
                    .scaleEffect(state.duckSheetOpen ? 0.93 : 1, anchor: .top)
                    .offset(y: state.duckSheetOpen ? 54 : 0)
                    .clipShape(RoundedRectangle(cornerRadius: state.duckSheetOpen ? 40 : 56, style: .continuous))
                    .animation(sheetEase, value: state.duckSheetOpen)

                DuckSheet()
                    .offset(y: state.duckSheetOpen ? 64 : 874 * 1.05)
                    .animation(sheetEase, value: state.duckSheetOpen)

                FeaturePopup()
                EggSheet()
            }
            .coordinateSpace(name: "screen")
        }
        .statusBarHidden(false)
    }

    private var chat: some View {
        ZStack(alignment: .topLeading) {
            ChatWallpaper().frame(width: 402, height: 874).clipped()

            MessageList(messages: state.messages)
                .frame(width: 402)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.top, 116)
                .padding(.bottom, composerHeight + 10 + keyboard.overlap)
                .frame(height: 874)

            ChatHeader(isTyping: state.chloeIsTyping)
                .frame(width: 402)

            ComposerView(text: $state.draft, onSend: { state.send() }, onMultilineChange: { state.draftBecameMultiline($0) })
                .background(GeometryReader { g in Color.clear.preference(key: ComposerHeightKey.self, value: g.size.height) })
                .onPreferenceChange(ComposerHeightKey.self) { composerHeight = $0 }
                .frame(width: 402, height: 874 - keyboard.overlap, alignment: .bottomLeading)

            ChatDuckView(onTap: { state.openDuckSheet() })
            EggView(onTap: { withAnimation(sheetEase) { state.eggSheetOpen = true } })

            // dims the chat while a sheet is open; a tap on it closes the sheet
            Color.black.opacity(state.duckSheetOpen || state.eggSheetOpen ? 0.25 : 0)
                .allowsHitTesting(state.duckSheetOpen || state.eggSheetOpen)
                .onTapGesture {
                    withAnimation(sheetEase) { state.duckSheetOpen = false; state.eggSheetOpen = false }
                }
                .animation(.easeInOut(duration: 0.5), value: state.duckSheetOpen || state.eggSheetOpen)
        }
        .frame(width: 402, height: 874)
        .animation(.timingCurve(0.32, 0.72, 0, 1, duration: 0.25), value: keyboard.overlap)
    }
}

private struct ComposerHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 70
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// How far the keyboard covers the screen (the composer sits 8 pt above it instead of 28 pt above the home bar).
@MainActor
final class KeyboardObserver: ObservableObject {
    @Published var overlap: CGFloat = 0
    private var bag = Set<AnyCancellable>()

    init() {
        NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)
            .merge(with: NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification))
            .receive(on: RunLoop.main)
            .sink { [weak self] n in
                guard let end = n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
                let screen = UIScreen.main.bounds
                let scale = screen.width / 402
                let covered = max(0, screen.maxY - end.minY) / scale
                self?.overlap = n.name == UIResponder.keyboardWillHideNotification ? 0 : max(0, covered - 20)
            }
            .store(in: &bag)
    }
}
