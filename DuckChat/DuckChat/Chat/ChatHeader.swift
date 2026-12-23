import SwiftUI

/// Chat header: back button, name + status pill, avatar (all liquid glass), at the Figma positions.
struct ChatHeader: View {
    var name = "Chloe"
    var isTyping = false

    var body: some View {
        ZStack(alignment: .top) {
            // back
            Image("ChatBack").renderingMode(.template).resizable()
                .foregroundStyle(Color(hex: 0x1A1A1A))
                .frame(width: 44, height: 44)
                .background(GlassBackground(cornerRadius: 22))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 16)
                .accessibilityLabel("Back")

            // title
            VStack(spacing: 0) {
                Text(name).tgFont(17, .semibold, tracking: -0.43).foregroundStyle(.black).frame(height: 20)
                status.frame(height: 16)
            }
            .padding(.horizontal, 36)
            .frame(minWidth: 136, minHeight: 44)
            .background(GlassBackground(cornerRadius: 22))

            // avatar
            Text("C").tgFont(18, .semibold, tracking: -0.2).foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(Circle().fill(Theme.avatarGradient))
                .padding(3)
                .background(GlassBackground(cornerRadius: 22))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 16)
        }
        .padding(.top, 62)
    }

    @ViewBuilder private var status: some View {
        if isTyping {
            HStack(spacing: 0) {
                Text("typing").tgFont(13, tracking: -0.08)
                TypingDots()
            }
            .foregroundStyle(Theme.accent)
        } else {
            Text("online").tgFont(13, tracking: -0.08).foregroundStyle(Theme.accent)
        }
    }
}

/// "typing..." dots that pulse one after another.
struct TypingDots: View {
    var body: some View {
        TimelineView(.animation) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            HStack(spacing: 0) {
                ForEach(0..<3) { i in
                    let phase = (t - Double(i) * 0.2).truncatingRemainder(dividingBy: 1.2) / 1.2
                    Text(".").tgFont(13).opacity(phase < 0.3 ? 0.25 + 0.75 * phase / 0.3 : phase < 0.6 ? 1 - 0.75 * (phase - 0.3) / 0.3 : 0.25)
                }
            }
            .frame(width: 14, alignment: .leading)
        }
    }
}
