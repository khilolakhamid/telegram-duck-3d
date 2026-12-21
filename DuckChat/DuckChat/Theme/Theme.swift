import SwiftUI

/// Colours, gradients and type, measured from Telegram iOS screenshots and the Figma file.
enum Theme {
    // Telegram
    static let accent = Color(hex: 0x007AFF)
    static let outgoingBubble = Color(hex: 0xE6FDCB)
    static let outgoingMeta = Color(hex: 0x53A141)
    static let incomingMeta = Color(hex: 0x79818B)
    static let datePill = Color(hex: 0x72A254)
    static let placeholder = Color(red: 60 / 255, green: 60 / 255, blue: 67 / 255).opacity(0.5)
    static let iconGrey = Color(hex: 0x7C807E)
    static let sheetBackground = Color(hex: 0xEFEFF3)
    static let secondaryText = Color(hex: 0x8E8E93)
    static let sectionHeader = Color(hex: 0x6D6D71)
    static let separator = Color(hex: 0xC8C7CB)
    static let chevron = Color(hex: 0xBAB9BD)
    static let pressed = Color(hex: 0xE5E5EA)
    static let dotOff = Color(hex: 0xB9B9BB)
    static let dotOn = Color(hex: 0xFFA90A)
    static let barTrack = Color(hex: 0xE9E9EE)

    // Duck orange
    static let sendGradient = LinearGradient(colors: [Color(hex: 0x4590F7), Color(hex: 0x3379EE)], startPoint: .top, endPoint: .bottom)
    /// "Unlock My Duck" / "Got It" (from the "Bot Start Button" sample)
    static let buttonGradient = LinearGradient(stops: [
        .init(color: Color(hex: 0xDD7B30), location: 0), .init(color: Color(hex: 0xE59240), location: 0.3),
        .init(color: Color(hex: 0xECAD4D), location: 0.6), .init(color: Color(hex: 0xF2C65B), location: 0.85),
        .init(color: Color(hex: 0xF6D163), location: 1)], startPoint: .leading, endPoint: .trailing)
    static let levelGradient = LinearGradient(colors: [Color(hex: 0xF5AC38), Color(hex: 0xE87A25)], startPoint: .leading, endPoint: .trailing)
    static let footGradient = LinearGradient(colors: [Color(hex: 0xFFB21A), Color(hex: 0xF5631A)], startPoint: .top, endPoint: .bottom)
    static let avatarGradient = LinearGradient(colors: [Color(hex: 0xF8CF79), Color(hex: 0xF2A866)], startPoint: .top, endPoint: .bottom)
    static let sheetGradient = LinearGradient(stops: [
        .init(color: Color(hex: 0xFEFEFF), location: 0), .init(color: Color(hex: 0xF8F8FA), location: 0.17),
        .init(color: Color(hex: 0xF1F1F5), location: 0.33), .init(color: Color(hex: 0xEFEFF3), location: 1)], startPoint: .top, endPoint: .bottom)

    /// Feature icon squares, yellow → red down the list.
    static let featureGradients: [(UInt32, UInt32)] = [
        (0xFFBF1F, 0xFFA914), (0xFFA51C, 0xFF8F12), (0xFF8A1E, 0xFF7314),
        (0xFF6F24, 0xF5531A), (0xF9572A, 0xEC3F20), (0xF2452C, 0xDF2E22),
    ]
    static func featureGradient(_ i: Int) -> LinearGradient {
        let g = featureGradients[min(i, featureGradients.count - 1)]
        return LinearGradient(colors: [Color(hex: g.0), Color(hex: g.1)], startPoint: UnitPoint(x: 0.3, y: 0), endPoint: UnitPoint(x: 0.7, y: 1))
    }

    /// Duck Evolution task icons
    static let taskColors = [Color(hex: 0xFF9F0A), Color(hex: 0xFF7A1A), Color(hex: 0xF5531A)]
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

extension View {
    /// SF Pro with Telegram's tracking.
    func tgFont(_ size: CGFloat, _ weight: Font.Weight = .regular, tracking: CGFloat = 0) -> some View {
        font(.system(size: size, weight: weight)).tracking(tracking)
    }
}

/// The screen is laid out in iPhone 17 points (402 × 874), like the Figma file, and scaled to the device.
struct DesignCanvas<Content: View>: View {
    static var size: CGSize { CGSize(width: 402, height: 874) }
    @ViewBuilder var content: () -> Content

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width / Self.size.width
            content()
                .frame(width: Self.size.width, height: max(Self.size.height, geo.size.height / s), alignment: .topLeading)
                .scaleEffect(s, anchor: .topLeading)
        }
        .ignoresSafeArea()
    }
}

/// Telegram's liquid-glass control background.
struct GlassBackground: View {
    var cornerRadius: CGFloat
    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(.ultraThinMaterial)
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).fill(Color(red: 242 / 255, green: 1, blue: 244 / 255).opacity(0.66)))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).strokeBorder(.white.opacity(0.75), lineWidth: 0.75))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).stroke(Color(red: 60 / 255, green: 90 / 255, blue: 60 / 255).opacity(0.10), lineWidth: 0.5))
            .shadow(color: Color(red: 40 / 255, green: 70 / 255, blue: 40 / 255).opacity(0.10), radius: 7, y: 4)
    }
}

/// White round close button (sheets and the white Duck Evolution page).
struct CloseButton: View {
    enum Style { case white, orangeGlass }
    var style: Style = .white
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            ZStack {
                if style == .white {
                    Circle().fill(.white.opacity(0.92))
                        .overlay(Circle().strokeBorder(.black.opacity(0.08), lineWidth: 0.5))
                        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
                } else {
                    Circle().fill(.ultraThinMaterial)
                        .overlay(Circle().fill(Color(red: 1, green: 150 / 255, blue: 0).opacity(0.55)))
                        .overlay(Circle().strokeBorder(.white.opacity(0.45), lineWidth: 0.75))
                        .shadow(color: Color(red: 180 / 255, green: 90 / 255, blue: 0).opacity(0.18), radius: 5, y: 2)
                }
                Image("Close").renderingMode(.template).resizable()
                    .frame(width: style == .white ? 22 : 16, height: style == .white ? 22 : 16)
                    .foregroundStyle(style == .white ? Color.black : Color.white)
            }
            .frame(width: 44, height: 44)
        }
        .buttonStyle(PressScaleStyle(scale: 0.94))
        .accessibilityLabel("Close")
    }
}

struct PressScaleStyle: ButtonStyle {
    var scale: CGFloat = 0.98
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? scale : 1)
    }
}
