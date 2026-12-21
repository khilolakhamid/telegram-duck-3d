import SwiftUI

/// The message composer, in its three Telegram states (sizes from the Figma file and Telegram iOS screenshots):
///  - empty: attach button, field with the sticker icon, mic;
///  - typing (one line): the mic goes away, the field reaches the right edge and holds emoji + the blue send capsule;
///  - several lines: the attach button grows into a pill with the AI button on top, an expand button shows,
///    and the field grows up to 5 lines.
/// Everything changes with a short smooth animation.
struct ComposerView: View {
    @Binding var text: String
    var onSend: () -> Void = {}
    var onMultilineChange: (Bool) -> Void = { _ in }
    /// The feature demos type into it themselves; the cursor and keyboard are not used there.
    var isDemo = false

    @State private var textHeight: CGFloat = 22
    @FocusState private var focused: Bool

    private var typing: Bool { !text.isEmpty }
    private var multi: Bool { textHeight > 26 }
    private var fieldHeight: CGFloat { max(42, min(textHeight, 22 * 5) + 20) }
    private var height: CGFloat { max(multi ? 82 : 42, fieldHeight) }

    private let ease = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.32)

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            attach
            field
            mic
        }
        .frame(width: 402, height: height + 28, alignment: .bottomLeading)
        .animation(ease, value: typing)
        .animation(ease, value: multi)
        .animation(.timingCurve(0.32, 0.72, 0, 1, duration: 0.22), value: fieldHeight)
        .onChange(of: multi) { _, m in onMultilineChange(m) }
    }

    // MARK: attach (+ AI when several lines)

    private var attach: some View {
        ZStack(alignment: .top) {
            Image("ComposerAI").renderingMode(.template).resizable()
                .foregroundStyle(.black)
                .frame(width: 19, height: 19)
                .padding(.top, 11.5)
                .opacity(typing && multi ? 1 : 0)
                .scaleEffect(typing && multi ? 1 : 0.5)
            Image("ComposerAttach").renderingMode(.template).resizable()
                .foregroundStyle(.black)
                .frame(width: typing ? 41 : 42, height: typing ? 41 : 42)
                .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(width: typing ? 41 : 42, height: typing && multi ? 82 : 42)
        .background(GlassBackground(cornerRadius: typing && multi ? 20.5 : 21))
        .clipShape(RoundedRectangle(cornerRadius: typing && multi ? 20.5 : 21, style: .continuous))
        .offset(x: typing ? 8 : 28, y: -28)
        .accessibilityLabel("Attach")
    }

    // MARK: field

    private var field: some View {
        ZStack(alignment: .bottomTrailing) {
            TextField("Message", text: $text, axis: .vertical)
                .lineLimit(1...5)
                .tgFont(17, tracking: -0.43)
                .foregroundStyle(.black)
                .tint(Theme.accent)
                .focused($focused)
                .disabled(isDemo)
                .submitLabel(.send)
                .onSubmit(onSend)
                .background(GeometryReader { g in Color.clear.preference(key: TextHeightKey.self, value: g.size.height) })
                .onPreferenceChange(TextHeightKey.self) { textHeight = $0 }
                .padding(.vertical, 10)
                .padding(.leading, typing ? 13 : 14)
                .padding(.trailing, typing ? 76 : 40)
                .frame(maxWidth: .infinity, alignment: .leading)

            // sticker icon (empty field)
            Image("ComposerSticker").resizable()
                .frame(width: 18, height: 18).opacity(typing ? 0 : 0.85)
                .scaleEffect(typing ? 0.5 : 1)
                .padding(.trailing, 12).padding(.bottom, 12)

            // emoji + send (typing)
            Image("ComposerEmoji").renderingMode(.template).resizable()
                .foregroundStyle(Theme.iconGrey)
                .frame(width: 22, height: 22)
                .padding(.trailing, 58).padding(.bottom, 10)
                .opacity(typing ? 1 : 0).scaleEffect(typing ? 1 : 0.5)

            Button(action: onSend) {
                Image("ComposerSend").renderingMode(.template).resizable()
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .offset(x: -1.2, y: -0.9)   // the plane's weight is on the right: 1.5 pt left of centre looks centred
                    .frame(width: 40, height: 34)
                    .background(Capsule().fill(Theme.sendGradient))
                    .overlay(Capsule().strokeBorder(.white.opacity(0.3), lineWidth: 0.75))
            }
            .padding(.trailing, 4).padding(.bottom, 4)
            .opacity(typing ? 1 : 0).scaleEffect(typing ? 1 : 0.5)
            .allowsHitTesting(typing)
            .accessibilityLabel("Send")

            // expand (several lines)
            Image("ComposerExpand").renderingMode(.template).resizable()
                .foregroundStyle(Theme.iconGrey)
                .frame(width: 20, height: 20)
                .frame(maxHeight: .infinity, alignment: .top)
                .padding(.top, 10).padding(.trailing, 14)
                .opacity(typing && multi ? 1 : 0).scaleEffect(typing && multi ? 1 : 0.5)
        }
        .frame(width: typing ? 339 : 250, height: fieldHeight)
        .background(GlassBackground(cornerRadius: 21))
        .offset(x: typing ? 55 : 76, y: -28)
        .contentShape(Rectangle())
        .onTapGesture { if !isDemo { focused = true } }
    }

    // MARK: mic

    private var mic: some View {
        Image("ComposerMic").renderingMode(.template).resizable()
            .foregroundStyle(.black)
            .frame(width: 42, height: 42)
            .background(GlassBackground(cornerRadius: 21))
            .opacity(typing ? 0 : 1).scaleEffect(typing ? 0.5 : 1)
            .offset(x: 332, y: -28)
            .accessibilityLabel("Voice message")
    }
}

private struct TextHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 22
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}
