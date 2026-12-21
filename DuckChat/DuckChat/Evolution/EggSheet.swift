import SwiftUI

/// Egg sheet (a quick tap on our egg opens it), laid out like Telegram's Rating sheet in the duck's orange:
/// a floating card with the level bubble and bar, a note about the egg, and three tasks.
/// The chat behind stays where it is, only dimmed.
struct EggSheet: View {
    @EnvironmentObject private var state: DuckChatState
    @State private var playToken = 0

    private struct Task_ { let icon: String; let title: String; let tag: String; let done: Bool; let text: String }
    private let tasks: [Task_] = [
        .init(icon: "TaskChat", title: "Chat with New People", tag: "3 OF 7", done: false, text: "Start a chat with seven different people."),
        .init(icon: "TaskGift", title: "Send Gifts", tag: "DONE", done: true, text: "Send gifts worth 500 Stars in total: one big gift or a few small ones."),
        .init(icon: "TaskChannels", title: "Join 2 Channels", tag: "1 OF 2", done: false, text: "Subscribe to two channels and stay active for a week."),
    ]

    private let ease = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.5)

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                Text("Duck Evolution").tgFont(17, .semibold, tracking: -0.43).foregroundStyle(.black)
                    .frame(maxWidth: .infinity).padding(.top, 27)
                CloseButton { close() }.padding(16)
            }

            LevelProgress(from: 1, playToken: playToken)
                .padding(.horizontal, 20).padding(.top, 16)

            Text("Your egg is getting closer to hatching.\nKeep going to see who is inside.")
                .tgFont(14, tracking: -0.15).foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24).padding(.top, 16)

            Text("Your duck evolves as you stay active on Telegram. Here's how to level up:")
                .tgFont(16, tracking: -0.3).foregroundStyle(.black)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32).padding(.top, 24)

            VStack(alignment: .leading, spacing: 20) {
                ForEach(Array(tasks.enumerated()), id: \.offset) { i, t in
                    HStack(alignment: .top, spacing: 16) {
                        Image(t.icon).renderingMode(.template).resizable()
                            .foregroundStyle(Theme.taskColors[i])
                            .frame(width: 30, height: 30).padding(.top, 2)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(t.title).tgFont(16, .semibold, tracking: -0.3).foregroundStyle(.black)
                            (Text(t.tag).font(.system(size: 11, weight: .semibold)).tracking(0.2).foregroundColor(.clear) + Text("\u{2007}\u{2007}").foregroundColor(.clear) + Text(t.text))
                                .tgFont(14, tracking: -0.15).foregroundStyle(Theme.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                                .overlay(alignment: .topLeading) { tag(t.tag, done: t.done).offset(y: 1) }
                        }
                    }
                }
            }
            .padding(.leading, 22).padding(.trailing, 24).padding(.top, 26)
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 0)

            Button { close() } label: {
                Text("Got It").tgFont(17, .semibold, tracking: -0.43).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 50)
                    .background(Capsule().fill(Theme.buttonGradient))
                    .shadow(color: .black.opacity(0.12), radius: 12, y: 8)
            }
            .buttonStyle(PressScaleStyle())
            .padding(.horizontal, 28).padding(.bottom, 26)
        }
        .frame(width: 388, height: 874 - 200 - 7)
        .background(.white)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 44, bottomLeadingRadius: 48, bottomTrailingRadius: 48, topTrailingRadius: 44, style: .continuous))
        .shadow(color: .black.opacity(0.08), radius: 12, y: -2)
        .offset(x: 7, y: state.eggSheetOpen ? 200 : 874 + 20)
        .animation(ease, value: state.eggSheetOpen)
        .allowsHitTesting(state.eggSheetOpen)
        .onChange(of: state.eggSheetOpen) { _, open in if open { playToken += 1 } }   // the level-up plays on every opening
    }

    private func tag(_ text: String, done: Bool) -> some View {
        Text(text).font(.system(size: 11, weight: .semibold)).tracking(0.2)
            .foregroundStyle(done ? Color.white : Color(hex: 0xE87A25))
            .padding(.horizontal, 6).padding(.vertical, 1)
            .background(RoundedRectangle(cornerRadius: 5).fill(done ? AnyShapeStyle(Theme.levelGradient) : AnyShapeStyle(Color(hex: 0xFDEEDC))))
    }

    private func close() { state.eggSheetOpen = false }
}

/// Level bubble + bar, with the Boost Channel level-up: the bar fills, the bubble rides on the end of the fill,
/// leaning back as it speeds up and swinging upright on a spring when it stops; its tail slides from the left
/// corner to the right one, and the number goes up. The bubble keeps its size the whole time.
struct LevelProgress: View {
    var from: Int
    var playToken: Int

    @StateObject private var anim = LevelUpAnimator()
    private let bubbleWidth: CGFloat = 80
    private let tailWidth: CGFloat = 16

    var body: some View {
        GeometryReader { g in
            let barW = g.size.width, p = CGFloat(anim.progress)
            ZStack(alignment: .topLeading) {
                // bar
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.barTrack)
                    Capsule().fill(Theme.levelGradient).frame(width: max(0, barW * p))
                    HStack {
                        Text("Level \(from)"); Spacer(); Text("Level \(from + 1)")
                    }
                    .tgFont(15, .semibold)
                    .foregroundStyle(anim.isFilling ? Color.white : .black)
                    .animation(.easeInOut(duration: 0.2), value: anim.isFilling)
                    .padding(.horizontal, 14)
                }
                .frame(height: 30)
                .offset(y: 66)

                bubble(p: p)
                    .rotationEffect(.degrees(anim.rotation), anchor: UnitPoint(x: p, y: 1))
                    .offset(x: p * (barW - bubbleWidth))
            }
        }
        .frame(height: 96)
        .onChange(of: playToken, initial: true) { _, _ in anim.play(from: from) }
    }

    private func bubble(p: CGFloat) -> some View {
        HStack(spacing: 7) {
            Image("LevelBadge").renderingMode(.template).resizable().foregroundStyle(.white).frame(width: 22, height: 23)
            Text("\(anim.number)").tgFont(26, .bold, tracking: -0.3).foregroundStyle(.white)
                .id(anim.number)
                .transition(.scale(scale: 0.4).combined(with: .opacity).animation(.spring(response: 0.45, dampingFraction: 0.5)))
        }
        .padding(.leading, 15).padding(.trailing, 20)
        .frame(width: bubbleWidth, height: 50)
        .background(UnevenRoundedRectangle(topLeadingRadius: 25, bottomLeadingRadius: min(25, p * 100),
                                           bottomTrailingRadius: min(25, (1 - p) * 100), topTrailingRadius: 25, style: .continuous)
            .fill(Theme.levelGradient))
        .overlay(alignment: .bottomLeading) {
            BubbleTail(tip: p)
                .fill(tailColor(p))
                .frame(width: tailWidth, height: 14)
                .offset(x: p * (bubbleWidth - tailWidth), y: 12)
        }
        .shadow(color: Color(hex: 0xE87A25).opacity(0.25), radius: 8, y: 6)
    }

    /// The bubble's gradient colour right above the tail, so the tail has no seam.
    private func tailColor(_ p: CGFloat) -> Color {
        let g = Double((p * (bubbleWidth - tailWidth) + tailWidth / 2) / bubbleWidth)
        func c(_ a: Double, _ b: Double) -> Double { (a + (b - a) * g) / 255 }
        return Color(red: c(245, 232), green: c(172, 122), blue: c(56, 37))
    }
}

/// The bubble's tail: a wedge from its bottom down to the tip. The side facing the middle of the bubble is curved in,
/// the outer side is straight, so at the ends it simply continues the bubble's edge (like Telegram).
struct BubbleTail: Shape {
    var tip: CGFloat   // 0 = left corner, 1 = right corner
    var animatableData: CGFloat { get { tip } set { tip = newValue } }

    func path(in r: CGRect) -> Path {
        let w = r.width, h = r.height, tx = tip * w
        var p = Path()
        p.move(to: CGPoint(x: 0, y: -2))                 // 2 pt into the bubble: no seam
        p.addLine(to: CGPoint(x: w, y: -2))
        p.addQuadCurve(to: CGPoint(x: tx, y: h), control: CGPoint(x: tx + (w - tx) * 0.15, y: h * 0.2))
        p.addQuadCurve(to: CGPoint(x: 0, y: -2), control: CGPoint(x: tx * 0.15, y: h * 0.2))
        p.closeSubpath()
        return p
    }
}

/// Runs the level-up: 0.7 s after opening, the bar fills in 0.9 s (ease in-out); the bubble leans against
/// the motion and settles on a spring; the number goes up at 60 %.
@MainActor
final class LevelUpAnimator: ObservableObject {
    @Published private(set) var progress: Double = 0
    @Published private(set) var rotation: Double = 0
    @Published private(set) var number = 1
    @Published private(set) var isFilling = false
    private var task: Task<Void, Never>?

    func play(from level: Int) {
        task?.cancel()
        progress = 0; rotation = 0; number = level; isFilling = false
        task = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(700))
            guard let self, !Task.isCancelled else { return }
            self.isFilling = true
            let duration = 0.9
            var t = 0.0, prev = 0.0, rot = 0.0, vel = 0.0, leveled = false
            let ease = { (x: Double) in x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2 }
            let dt = 1.0 / 60
            while !Task.isCancelled {
                t += dt
                let x = min(1, t / duration), p = ease(x)
                let speed = (p - prev) / dt; prev = p
                let target = -speed * 3.5                                 // leans back against the motion
                vel += ((target - rot) * 180 - vel * 14) * dt; rot += vel * dt   // springy, so it swings when it stops
                if !leveled && p > 0.6 {
                    leveled = true
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.5)) { self.number = level + 1 }
                }
                self.progress = p; self.rotation = rot
                if x >= 1 && abs(rot) < 0.05 && abs(vel) < 0.5 { self.rotation = 0; break }
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }
}
