import SwiftUI
import Lottie

/// Custom Name page: the phone shows a settings page (laid out like Telegram's Location page) with the animated
/// chick-in-egg sticker on top. The empty "Duck Name" field gets tapped and "Jack" is typed in, then it starts again.
struct CustomNamePage: View {
    var isActive: Bool
    @State private var name = ""
    @State private var focused = false

    var body: some View {
        DemoPhone(anchor: .top) { screen }
            .task(id: isActive) {
                guard isActive else { return }
                while !Task.isCancelled {
                    name = ""; focused = false
                    try? await Task.sleep(for: .milliseconds(400))
                    focused = true                                   // tapped: the cursor shows
                    try? await Task.sleep(for: .milliseconds(250))
                    for ch in "Jack" { name.append(ch); try? await Task.sleep(for: .milliseconds(170)) }
                    try? await Task.sleep(for: .milliseconds(900))
                    focused = false                                  // done typing
                    try? await Task.sleep(for: .milliseconds(2600))
                }
            }
    }

    private var screen: some View {
        ZStack(alignment: .top) {
            Color(hex: 0xEFEFF4)
            DemoStatusBar()

            // back + title
            Image(systemName: "chevron.left").font(.system(size: 19, weight: .medium)).foregroundStyle(.black)
                .frame(width: 44, height: 44)
                .background(Circle().fill(.white).shadow(color: .black.opacity(0.06), radius: 4, y: 2))
                .overlay(Circle().strokeBorder(.black.opacity(0.12), lineWidth: 0.5))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 16).padding(.top, 64)
            Text("Duck Name").tgFont(17, .semibold, tracking: -0.43).foregroundStyle(.black).padding(.top, 74)

            // the sticker plays only while its page is on screen
            LottieView(animation: .named("NameSticker"))
                .playbackMode(isActive ? .playing(.toProgress(1, loopMode: .loop)) : .paused(at: .progress(0)))
                .frame(width: 130, height: 130)
                .padding(.top, 112)

            Text("Give your duck a name. Your friends will see it in your chats.")
                .tgFont(17, tracking: -0.43).foregroundStyle(Color(hex: 0x6D6D72))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40).padding(.top, 256)

            HStack(spacing: 1) {
                if !name.isEmpty { Text(name).foregroundStyle(.black) }
                if focused { Caret() }
                if name.isEmpty { Text("Duck Name").foregroundStyle(Color(hex: 0xC4C4C7)) }
                Spacer(minLength: 0)
            }
            .tgFont(17, tracking: -0.43)
            .padding(.horizontal, 17)
            .frame(height: 52)
            .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(.white))
            .padding(.horizontal, 16).padding(.top, 330)

            Text("You can change the name at any time.")
                .tgFont(13, tracking: -0.08).foregroundStyle(Color(hex: 0x6D6D72))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 33).padding(.top, 390)
        }
        .frame(width: 402, height: 874)
    }
}

/// Orange blinking text cursor.
struct Caret: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { tl in
            let on = Int(tl.date.timeIntervalSinceReferenceDate * 2) % 2 == 0
            RoundedRectangle(cornerRadius: 1).fill(Color(hex: 0xF5A23A)).frame(width: 2, height: 22).opacity(on ? 1 : 0)
        }
    }
}
