import SwiftUI

/// The six Telegram Duck features (sheet rows and feature cards share this list).
enum DuckFeature: Int, CaseIterable, Identifiable {
    case evolution, reactions, typingBuddy, uniqueSkins, animations, customName
    var id: Int { rawValue }

    var title: String {
        switch self {
        case .evolution: "Duck Evolution"
        case .reactions: "Reactions"
        case .typingBuddy: "Typing Buddy"
        case .uniqueSkins: "Unique Skins"
        case .animations: "Animations"
        case .customName: "Custom Name"
        }
    }
    var subtitle: String {
        switch self {
        case .evolution: "Complete tasks, earn progress, and level up your duck."
        case .reactions: "Your duck reacts to your actions and expresses emotions along with you."
        case .typingBuddy: "Your duck reacts to your typing and shows others what you're doing in real time."
        case .uniqueSkins: "Discover and get exclusive skins to give your duck a unique look."
        case .animations: "Customize your duck's movements with different default and unique animations."
        case .customName: "Give your duck a name that makes it truly yours."
        }
    }
    /// White icon in the coloured square, at the size it has in the sheet.
    var icon: (name: String, size: CGSize) {
        switch self {
        case .evolution: ("FeatureEvolution", CGSize(width: 15, height: 15.7))
        case .reactions: ("FeatureReactions", CGSize(width: 22, height: 22))
        case .typingBuddy: ("FeatureTyping", CGSize(width: 20, height: 12.4))
        case .uniqueSkins: ("FeatureSkins", CGSize(width: 18, height: 20))
        case .animations: ("FeatureAnimations", CGSize(width: 22, height: 22))
        case .customName: ("FeatureCustomName", CGSize(width: 18, height: 15.7))
        }
    }
}

/// The duck sheet (opens on a tap on Chloe's duck): the duck turning among sparkles, its level and name,
/// what Telegram Duck includes, and "Unlock My Duck". Sizes measured from the Telegram Premium sheet.
struct DuckSheet: View {
    @EnvironmentObject private var state: DuckChatState

    var body: some View {
        ZStack(alignment: .topLeading) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    ZStack {
                        SparklesView(palette: SparklesView.palette(for: state.chloeSkin), isRunning: state.duckSheetOpen)
                            .frame(height: 230).offset(y: -10)
                        SheetDuckView()
                            .frame(height: 236)
                    }
                    .frame(height: 222, alignment: .top)

                    HStack(spacing: 5) {
                        LevelBadge(level: state.duckLevel)
                        Text(state.chloeSkin.duckName).tgFont(19, .bold, tracking: -0.4).foregroundStyle(.black)
                    }
                    .frame(height: 24)

                    (Text("Duck skins are a premium feature.\nOther features included in ") + Text("Telegram Duck").fontWeight(.semibold) + Text(":"))
                        .tgFont(15, tracking: -0.23).foregroundStyle(.black)
                        .multilineTextAlignment(.center)
                        .padding(.top, 6)

                    Text("WHAT'S INCLUDED").tgFont(13, tracking: -0.08).foregroundStyle(Theme.sectionHeader)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(EdgeInsets(top: 30, leading: 16, bottom: 7, trailing: 0))

                    FeatureList(features: DuckFeature.allCases) { state.openFeature($0.rawValue) }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 112 + 64)   // the sheet runs 64 pt past the screen bottom
            }

            CloseButton { state.closeDuckSheet() }
                .padding(16)

            UnlockButton(title: "Unlock My Duck", isVisible: state.duckSheetOpen) { state.unlockMyDuck() }
                .padding(.horizontal, 30)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 30 + 64)
        }
        .frame(width: 402, height: 874)
        .background(Theme.sheetGradient)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 48, topTrailingRadius: 48, style: .continuous))
        .allowsHitTesting(state.duckSheetOpen)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Duck")
    }
}

/// Grouped list of features (white card, icons in coloured squares, separators, chevrons).
struct FeatureList: View {
    let features: [DuckFeature]
    var onSelect: (DuckFeature) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(features.enumerated()), id: \.element.id) { i, f in
                Button { onSelect(f) } label: { FeatureRow(feature: f, gradient: Theme.featureGradient(i), separator: i > 0) }
                    .buttonStyle(RowPressStyle())
            }
        }
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

struct FeatureRow: View {
    let feature: DuckFeature
    let gradient: LinearGradient
    var separator: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 17) {
            RoundedRectangle(cornerRadius: 7.5, style: .continuous).fill(gradient)
                .frame(width: 30, height: 30)
                .overlay(Image(feature.icon.name).renderingMode(.template).resizable()
                    .foregroundStyle(.white)
                    .frame(width: feature.icon.size.width, height: feature.icon.size.height))
                .frame(maxHeight: .infinity, alignment: .top)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 1) {
                Text(feature.title).tgFont(17, tracking: -0.43).foregroundStyle(.black)
                Text(feature.subtitle).tgFont(13, tracking: -0.08).foregroundStyle(Color(hex: 0x8E8E92))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) {
                if separator { Rectangle().fill(Theme.separator).frame(height: 0.5).offset(y: -13).padding(.trailing, -31) }
            }
            Image("Chevron").renderingMode(.template).resizable().foregroundStyle(Theme.chevron).frame(width: 15, height: 15)
        }
        .padding(EdgeInsets(top: 13, leading: 16, bottom: 13, trailing: 15))
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct RowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background(configuration.isPressed ? Theme.pressed : .clear)
    }
}

/// Level badge before the duck's name: the duck-foot shape with the level number inside.
struct LevelBadge: View {
    var level: Int
    var body: some View {
        Image("LevelBadge").renderingMode(.template).resizable()
            .foregroundStyle(LinearGradient(colors: [Color(hex: 0xF5AC38), Color(hex: 0xE87A25)], startPoint: .top, endPoint: .bottom))
            .frame(width: 22, height: 23)
            .overlay(alignment: .top) {
                Text("\(level)").tgFont(10.5, .bold, tracking: -0.4).foregroundStyle(.white).padding(.top, 5.5)
            }
            .accessibilityLabel("Level \(level)")
    }
}
