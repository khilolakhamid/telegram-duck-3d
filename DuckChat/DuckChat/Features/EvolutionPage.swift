import SwiftUI

/// Duck Evolution page: white, two duck feet stepping in place on top, then the title, the text and three ways
/// to level up (laid out like the Telegram Business pages).
struct EvolutionPage: View {
    var isActive: Bool

    private let tasks: [(icon: String, title: String, text: String)] = [
        ("TaskChat", "Chat with People", "Message friends and new contacts every day to earn progress."),
        ("TaskGift", "Send Gifts", "Give collectible gifts and spend Stars to level up faster."),
        ("TaskChannels", "Join Channels", "Subscribe to channels and stay active to gain more levels."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            WalkingFeet(isRunning: isActive).frame(height: 150)
            Text("Duck Evolution").tgFont(22, .bold, tracking: -0.4).foregroundStyle(.black).padding(.top, 6)
            Text("Level up your duck by being active on Telegram in these simple ways.")
                .tgFont(15, tracking: -0.24).foregroundStyle(.black)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 26).padding(.top, 6)
            VStack(alignment: .leading, spacing: 16) {
                ForEach(Array(tasks.enumerated()), id: \.offset) { i, t in
                    HStack(alignment: .top, spacing: 16) {
                        Image(t.icon).renderingMode(.template).resizable()
                            .foregroundStyle(Theme.taskColors[i])
                            .frame(width: 28, height: 28).padding(.top, 2)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t.title).tgFont(16, .semibold, tracking: -0.3).foregroundStyle(.black)
                            Text(t.text).tgFont(14, tracking: -0.15).foregroundStyle(Theme.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .padding(.leading, 24).padding(.trailing, 26).padding(.top, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: FeaturePopup.cardWidth)
        .background(.white)
    }
}

/// Two duck feet (the level-badge shape, orange gradient) stepping in place, one after the other:
/// each lifts a little and steps forward along the way its toes point, then comes down with a small squash (a stomp).
struct WalkingFeet: View {
    var isRunning: Bool
    static let period = 1.3

    var body: some View {
        TimelineView(.animation(paused: !isRunning)) { tl in
            let time = tl.date.timeIntervalSinceReferenceDate / Self.period
            ZStack {
                foot(side: -1, phase: 0, time: time)
                foot(side: 1, phase: 0.5, time: time)
            }
            .frame(maxWidth: .infinity)
            .offset(y: 52 + 23 - 75)   // the feet stand where they are in the web prototype (top 52 of 150)
        }
    }

    private func foot(side: Double, phase: Double, time: Double) -> some View {
        let a = 30.0 * .pi / 180, d = (sin(a), -cos(a)), pp = (cos(a), sin(a)), off = 28.0, A = 7.0
        let t = (time + phase).truncatingRemainder(dividingBy: 1)
        let k = -cos(2 * .pi * t) * A                                    // forward and back along the toes, in place
        let scale: Double = t < 0.5 ? 1 + 0.1 * sin(2 * .pi * t)         // lifted while stepping forward
            : t < 0.62 ? 1 - 0.08 * sin(.pi * (t - 0.5) / 0.12)            // stomp: squashes as it lands
            : 1
        return Image("LevelBadge").renderingMode(.template).resizable()
            .foregroundStyle(Theme.footGradient)
            .frame(width: 44, height: 46)
            .shadow(color: Color(hex: 0xF5631A).opacity(0.25), radius: 4, y: 6)
            .rotationEffect(.degrees(30))
            .scaleEffect(scale)
            .offset(x: d.0 * k + pp.0 * off * side, y: d.1 * k + pp.1 * off * side)
    }
}
