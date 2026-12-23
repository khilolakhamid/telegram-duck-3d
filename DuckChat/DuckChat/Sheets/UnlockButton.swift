import SwiftUI

/// "Unlock My Duck": orange gradient capsule with a soft light sweep.
/// The sweep plays right away when the button appears, then every 5 seconds.
struct UnlockButton: View {
    var title: String
    var isVisible: Bool = true
    var action: () -> Void

    @State private var start = Date()

    var body: some View {
        Button(action: action) {
            Text(title)
                .tgFont(17, .semibold, tracking: -0.43)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(Theme.buttonGradient)
                .overlay { shimmer }
                .clipShape(Capsule())
                .shadow(color: .black.opacity(0.12), radius: 12, y: 8)
        }
        .buttonStyle(PressScaleStyle(scale: 0.98))
        .onChange(of: isVisible) { _, v in if v { start = Date() } }
    }

    private var shimmer: some View {
        TimelineView(.animation(paused: !isVisible)) { tl in
            GeometryReader { g in
                let t = tl.date.timeIntervalSince(start) - 0.35
                let cycle = t < 0 ? 0 : (t.truncatingRemainder(dividingBy: 5)) / 5
                let k = min(1, cycle / 0.22)                     // the sweep takes the first 22 % of each 5 s
                let eased = k < 0.5 ? 2 * k * k : 1 - pow(-2 * k + 2, 2) / 2
                let w = g.size.width * 0.45
                let x = -1.2 * w + eased * (2.5 * w + 1.2 * w)
                LinearGradient(stops: [
                    .init(color: .white.opacity(0), location: 0), .init(color: .white.opacity(0.18), location: 0.35),
                    .init(color: .white.opacity(0.55), location: 0.5), .init(color: .white.opacity(0.18), location: 0.65),
                    .init(color: .white.opacity(0), location: 1)], startPoint: .leading, endPoint: .trailing)
                    .frame(width: w)
                    .rotationEffect(.degrees(15))
                    .offset(x: t < 0 ? -2 * w : x)
            }
            .allowsHitTesting(false)
        }
    }
}
