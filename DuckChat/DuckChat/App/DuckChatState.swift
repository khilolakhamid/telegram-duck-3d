import SwiftUI
import Combine

struct ChatMessage: Identifiable, Equatable {
    enum Side { case outgoing, incoming }
    let id = UUID()
    var side: Side
    var text: String
    var time = "9:41"

    /// Emoji-only messages are shown big, without a bubble (as in Telegram).
    var isJumbo: Bool {
        !text.isEmpty && text.count <= 3 && text.allSatisfy { ch in
            guard let first = ch.unicodeScalars.first else { return false }
            return first.properties.isEmojiPresentation || (ch.unicodeScalars.count > 1 && first.properties.isEmoji)
        }
    }
}

/// What the ducks should do; each duck view listens and plays it on its rig.
enum DuckCommand {
    case react(DuckReaction)
    case startTyping, stopTyping
}

/// Our own duck's evolution stage: an egg first, then the duck.
enum MyDuckStage { case egg, duck }

/// The whole prototype's state: chat, Chloe's duck, our duck, and which sheet is open.
@MainActor
final class DuckChatState: ObservableObject {
    // Chloe's duck (left): Sister by default
    @Published var chloeSkin: DuckSkin = .sister
    @Published var chloeIdle: DuckIdle = .lookAround
    let chloeDuck = PassthroughSubject<DuckCommand, Never>()

    // Our duck (right): hidden until "Unlock My Duck"
    @Published var myDuckUnlocked = false
    @Published var myDuckStage: MyDuckStage = .egg
    let myDuck = PassthroughSubject<DuckCommand, Never>()

    // Chat
    @Published var messages: [ChatMessage] = [
        ChatMessage(side: .outgoing, text: "Hi"),
        ChatMessage(side: .incoming, text: "Hi"),
    ]
    @Published var chloeIsTyping = false
    @Published var draft = ""

    // Sheets
    @Published var duckSheetOpen = false
    @Published var featurePage: Int? = nil
    @Published var eggSheetOpen = false

    /// The level shown next to the duck's name in the sheet.
    let duckLevel = 12

    private var replyIndex = 0
    private let replies = ["How are you?", "What are you doing?", "See you soon!"]
    private var typingTask: Task<Void, Never>?

    // MARK: chat

    func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        messages.append(ChatMessage(side: .outgoing, text: text))
        draft = ""
        // our duck answers the emoji we sent (Kiss for love, Sad for sad, Laugh for laughing)
        if myDuckUnlocked, myDuckStage == .duck, let r = EmojiReactions.reaction(for: text) {
            myDuck.send(.react(r))
        }
    }

    /// Our duck types along while our message is longer than one line.
    func draftBecameMultiline(_ multi: Bool) {
        guard myDuckUnlocked, myDuckStage == .duck else { return }
        myDuck.send(multi ? .startTyping : .stopTyping)
    }

    /// Chloe sends a message; her duck reacts to its emoji.
    func chloeSends(_ text: String) {
        messages.append(ChatMessage(side: .incoming, text: text))
        if let r = EmojiReactions.reaction(for: text) { chloeDuck.send(.react(r)) }
    }

    /// Chloe types for a short while ("typing..." in the header, her duck types), then her message arrives.
    func chloeStartsTyping() {
        guard !chloeIsTyping else { return }
        chloeIsTyping = true
        chloeDuck.send(.startTyping)
        typingTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3.5))
            guard let self, !Task.isCancelled else { return }
            self.chloeStopsTyping()
        }
    }

    func chloeStopsTyping() {
        typingTask?.cancel()
        guard chloeIsTyping else { return }
        chloeIsTyping = false
        messages.append(ChatMessage(side: .incoming, text: replies[replyIndex % replies.count]))
        replyIndex += 1
        chloeDuck.send(.stopTyping)
    }

    /// A reaction on Chloe's duck; Kiss / Laugh / Sad come with three matching emoji from Chloe.
    func chloeReacts(_ r: DuckReaction) {
        if r == .typing { chloeIsTyping ? chloeStopsTyping() : chloeStartsTyping(); return }
        guard !chloeIsTyping else { return }
        if let e = r.chloeEmoji { messages.append(ChatMessage(side: .incoming, text: e)) }
        chloeDuck.send(.react(r))
    }

    // MARK: sheets

    func openDuckSheet() { duckSheetOpen = true }
    func closeDuckSheet() { duckSheetOpen = false }
    func openFeature(_ page: Int) { featurePage = page }
    func closeFeature() { featurePage = nil }

    /// "Unlock My Duck": everything closes and our duck pops into the chat.
    func unlockMyDuck() {
        featurePage = nil
        duckSheetOpen = false
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(.spring(response: 0.55, dampingFraction: 0.55)) { self?.myDuckUnlocked = true }
        }
    }
}
