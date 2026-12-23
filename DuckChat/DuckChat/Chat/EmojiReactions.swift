import Foundation

/// Which reaction an emoji in a message triggers. The last matching emoji in the text wins.
enum EmojiReactions {
    /// Love: the duck sends a kiss.
    static let love: [String] = ["❤️", "🩷", "🧡", "💛", "💚", "💙", "🩵", "💜", "🤎", "🖤", "🩶", "🤍", "❤️‍🔥", "❣️", "💕", "💞", "💓", "💗", "💖", "💘", "💝", "💟", "♥️", "🫶", "😘", "😚", "😗", "😙", "😽", "😻", "😿", "💋", "🫂"]
    /// Sad: the duck is sad.
    static let sad: [String] = ["😔", "😞", "🙁", "☹️", "😣", "😖", "😫", "😩", "😢", "😭", "😿", "💔", "❤️‍🩹", "😥", "😓", "😪", "😕"]
    /// Laughing: the duck laughs.
    static let laugh: [String] = ["😂", "🤣", "😆", "😁", "😄", "😃", "😀", "😹", "😸"]

    static func reaction(for text: String) -> DuckReaction? {
        var best: (index: String.Index, reaction: DuckReaction)?
        for (list, r) in [(love, DuckReaction.kiss), (sad, .sad), (laugh, .laugh)] {
            for e in list {
                // compare whole emoji (so "❤️‍🩹" is not read as "❤️"), ignoring the optional variation selector
                for ch in text.indices where String(text[ch]) == e || String(text[ch]) == e.replacingOccurrences(of: "\u{FE0F}", with: "") {
                    if best == nil || ch > best!.index { best = (ch, r) }
                }
            }
        }
        return best?.reaction
    }
}
