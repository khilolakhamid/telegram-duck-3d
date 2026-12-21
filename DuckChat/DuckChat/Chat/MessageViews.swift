import SwiftUI

/// A message bubble (measured from the Telegram iOS screenshot and the Figma file).
struct MessageBubble: View {
    let message: ChatMessage
    /// The tail shows only on the last bubble of a group.
    var showsTail = true

    private var outgoing: Bool { message.side == .outgoing }

    var body: some View {
        if message.isJumbo { jumbo } else { bubble }
    }

    private var meta: some View {
        HStack(spacing: 3) {
            Text(message.time).tgFont(11).monospacedDigit()
            if outgoing {
                Image("MessageChecks").renderingMode(.template).resizable().frame(width: 17, height: 10)
            }
        }
        .foregroundStyle(outgoing ? Theme.outgoingMeta : Theme.incomingMeta)
    }

    private var bubble: some View {
        // the invisible copy of the time keeps room for it at the end of the last line
        (Text(message.text) + Text(outgoing ? "\u{2007}\u{2007}9:41\u{2007}\u{2007}\u{2007}" : "\u{2007}\u{2007}9:41").font(.system(size: 11)).foregroundColor(.clear))
            .tgFont(17, tracking: -0.43)
            .foregroundStyle(.black)
            .lineSpacing(0)
            .padding(EdgeInsets(top: 5, leading: 11, bottom: 5, trailing: 6))
            .frame(minHeight: 32)
            .overlay(alignment: .bottomTrailing) { meta.padding(.trailing, 6).padding(.bottom, 4) }
            .background(alignment: outgoing ? .bottomTrailing : .bottomLeading) {
                ZStack(alignment: outgoing ? .bottomTrailing : .bottomLeading) {
                    RoundedRectangle(cornerRadius: 16, style: .continuous).fill(outgoing ? Theme.outgoingBubble : .white)
                    if showsTail {
                        Image(outgoing ? "BubbleTailOut" : "BubbleTailIn").renderingMode(.template).resizable()
                            .frame(width: 14, height: 18)
                            .foregroundStyle(outgoing ? Theme.outgoingBubble : .white)
                            .offset(x: outgoing ? 6 : -6)
                    }
                }
            }
            .frame(maxWidth: 300, alignment: outgoing ? .trailing : .leading)
    }

    /// Emoji-only message: big emoji with no bubble, the time in a small pill.
    private var jumbo: some View {
        HStack(alignment: .bottom, spacing: 6) {
            Text(message.text).font(.system(size: 40)).tracking(1)
            HStack(spacing: 3) {
                Text(message.time).tgFont(11).monospacedDigit()
                if outgoing { Image("MessageChecks").renderingMode(.template).resizable().frame(width: 17, height: 10) }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 7).frame(height: 16)
            .background(Capsule().fill(Color(red: 72 / 255, green: 100 / 255, blue: 70 / 255).opacity(0.45)))
            .padding(.bottom, 4)
        }
    }
}

struct DatePill: View {
    var text = "Today"
    var body: some View {
        Text(text).tgFont(13, .medium, tracking: -0.08).foregroundStyle(.white)
            .padding(.horizontal, 7.5).frame(height: 21)
            .background(Capsule().fill(Theme.datePill))
    }
}

/// The message list: bubbles stack up from the composer (last one ends 10 pt above it).
struct MessageList: View {
    let messages: [ChatMessage]
    var body: some View {
        VStack(spacing: 8) {
            Spacer(minLength: 0)
            DatePill().padding(.bottom, 2)
            ForEach(Array(messages.enumerated()), id: \.element.id) { i, m in
                let next = i + 1 < messages.count ? messages[i + 1] : nil
                let grouped = next?.side == m.side && !(next?.isJumbo ?? true) && !m.isJumbo
                MessageBubble(message: m, showsTail: !grouped)
                    .frame(maxWidth: .infinity, alignment: m.side == .outgoing ? .trailing : .leading)
                    .padding(.bottom, grouped ? -5 : 0)   // grouped like Telegram: one tail, 3 pt gap
                    .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .opacity))
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 2)
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: messages)
    }
}

/// Chat wallpaper (Figma "Chats – Personal": green gradient with the doodle pattern).
struct ChatWallpaper: View {
    var body: some View {
        Image("ChatWallpaper").resizable().scaledToFill()
    }
}
