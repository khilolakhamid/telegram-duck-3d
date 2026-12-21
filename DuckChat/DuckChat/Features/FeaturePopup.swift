import SwiftUI

/// Feature card (opens from a row in the duck sheet), measured from the Telegram Premium feature card:
/// a floating card with pages you swipe left and right. The yellow-orange gradient stays still behind the
/// pages, only what is on it swipes (Duck Evolution is a white page: the gradient only shows where the
/// next page has slid in). Dots and "Unlock My Duck" stay in place.
struct FeaturePopup: View {
    @EnvironmentObject private var state: DuckChatState
    @State private var page: Int? = 0

    private var isOpen: Bool { state.featurePage != nil }
    private let ease = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.5)
    static let cardWidth: CGFloat = 390
    static let artHeight: CGFloat = 390

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(isOpen ? 0.4 : 0)
                .allowsHitTesting(isOpen)
                .onTapGesture { state.closeFeature() }
                .animation(.easeInOut(duration: 0.4), value: isOpen)

            card
                .offset(y: isOpen ? 0 : 609 + 20)
                .animation(ease, value: isOpen)
                .padding(.bottom, 7)
        }
        .frame(width: 402, height: 874)
        .onChange(of: state.featurePage) { _, p in if let p { page = p } }
    }

    private var current: Int { page ?? 0 }

    private var card: some View {
        ZStack(alignment: .topLeading) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(DuckFeature.allCases) { f in
                        FeaturePageView(feature: f, isActive: isOpen && current == f.rawValue)
                            .frame(width: Self.cardWidth)
                            .id(f.rawValue)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $page)
            .coordinateSpace(name: "popupCard")

            // dots
            HStack(spacing: 9.5) {
                ForEach(DuckFeature.allCases) { f in
                    Circle().fill(f.rawValue == current ? Theme.dotOn : Theme.dotOff).frame(width: 8, height: 8)
                        .onTapGesture { withAnimation { page = f.rawValue } }
                }
            }
            .frame(width: Self.cardWidth)
            .offset(y: 508 - 4)
            .animation(.easeInOut(duration: 0.2), value: current)

            UnlockButton(title: "Unlock My Duck", isVisible: isOpen) { state.unlockMyDuck() }
                .padding(.horizontal, 29)
                .frame(width: Self.cardWidth)
                .offset(y: 531)

            // on the white Duck Evolution page the close button looks like the sheet's: white circle, black X
            CloseButton(style: current == DuckFeature.evolution.rawValue ? .white : .orangeGlass) { state.closeFeature() }
                .padding(15)
                .animation(.easeInOut(duration: 0.25), value: current)
        }
        .frame(width: Self.cardWidth, height: 609, alignment: .topLeading)
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: 44, style: .continuous))
    }
}

/// One page: the art on top (390 pt), then the title and text.
struct FeaturePageView: View {
    let feature: DuckFeature
    var isActive: Bool

    var body: some View {
        if feature == .evolution {
            EvolutionPage(isActive: isActive)
                .frame(maxHeight: .infinity, alignment: .top)
        } else {
            VStack(spacing: 0) {
                art
                    .frame(width: FeaturePopup.cardWidth, height: FeaturePopup.artHeight)
                    .background(FixedGradient())
                    .clipped()
                Text(feature.title).tgFont(17, .semibold, tracking: -0.43).foregroundStyle(.black)
                    .padding(.top, 26)
                Text(feature.subtitle).tgFont(16, tracking: -0.3).foregroundStyle(.black)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24).padding(.top, 6)
                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder private var art: some View {
        Group {
            switch feature {
            case .reactions: ReactionsDemoPage(isActive: isActive)
            case .typingBuddy: TypingBuddyDemoPage(isActive: isActive)
            case .uniqueSkins: UniqueSkinsPage(isActive: isActive)
            case .animations: AnimationsWheelPage(isActive: isActive)
            case .customName: CustomNamePage(isActive: isActive)
            case .evolution: EmptyView()
            }
        }
        // while swiping, the art turns a little in 3D, like Telegram Premium
        .scrollTransition(.interactive, axis: .horizontal) { content, phase in
            content.rotation3DEffect(.degrees(phase.value * -28), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
        }
    }
}

/// The gradient behind the pages: drawn inside each page but shifted by the page's position, so it looks still.
struct FixedGradient: View {
    var body: some View {
        GeometryReader { g in
            let x = g.frame(in: .named("popupCard")).minX
            Image("FeatureGradient").resizable().scaledToFill()
                .frame(width: FeaturePopup.cardWidth, height: FeaturePopup.artHeight)
                .offset(x: -x)
        }
        .clipped()
    }
}
