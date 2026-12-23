import Foundation

/// Everything the duck can wear, do and react with. Names match khilolakhamid/telegram-duck-3d.

enum DuckSkin: String, CaseIterable, Identifiable {
    case `default`
    case blackDuck = "black-duck"
    case froggy
    case littleDevil = "little-devil"
    case ragDoll = "rag-doll"
    case tiger
    case sister = "white-bow"   // "белый бантик", called Sister
    case zombie
    case dude

    var id: String { rawValue }

    var title: String {
        switch self {
        case .default: "Default"
        case .blackDuck: "Black Duck"
        case .froggy: "Froggy"
        case .littleDevil: "Little Devil"
        case .ragDoll: "Rag Doll"
        case .tiger: "Tiger"
        case .sister: "Sister"
        case .zombie: "Zombie"
        case .dude: "Dude"
        }
    }

    /// The duck's name in the sheet title: Sister is Daisy, every other skin is just Duck.
    var duckName: String { self == .sister ? "Daisy" : "Duck" }

    var modelPath: String { self == .default ? "models/duck.glb" : "skins/\(rawValue)/\(rawValue).glb" }

    /// Order of the Unique Skins showcase (only skins, no default duck).
    static let showcase: [DuckSkin] = [.blackDuck, .froggy, .littleDevil, .ragDoll, .tiger, .dude, .zombie, .sister]
}

/// Default animations: what the duck does when idle.
enum DuckIdle: String, CaseIterable, Identifiable {
    case lookAround = "LookAround"
    case sixSeven = "SixSeven"
    case snowman = "Snowman"
    case workout = "Workout"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .lookAround: "Default"
        case .sixSeven: "6 7"
        case .snowman: "Snowman"
        case .workout: "Workout"
        }
    }
    /// Prop shown only while this clip plays (it has its own clip of the same length).
    var propPath: String? {
        switch self {
        case .lookAround: nil
        case .sixSeven: "models/six-seven.glb"
        case .snowman: "models/snowfall.glb"
        case .workout: "models/dumbbell.glb"
        }
    }
    /// Shown on the Animations page wheel (the "bought" default animations).
    static let wheel: [DuckIdle] = [.workout, .sixSeven, .snowman]
}

/// Reactions and short actions.
enum DuckReaction: String, CaseIterable, Identifiable {
    case laugh = "Laugh", kiss = "Kiss", sad = "Sad", quack = "Quack", typing = "Typing"
    var id: String { rawValue }
    /// Laugh, Kiss and Sad play once, then the duck goes back to its default animation.
    var playsOnce: Bool { self == .laugh || self == .kiss || self == .sad }
    /// Chloe sends three matching emoji with the reaction.
    var chloeEmoji: String? {
        switch self {
        case .kiss: "❤️❤️❤️"
        case .laugh: "😂😂😂"
        case .sad: "😢😢😢"
        default: nil
        }
    }
}

enum DuckClip {
    static let dance = "Dance"
    static let pet = "Pet"
    static let quack = "Quack"
    static let typing = "Typing"
    static let typingEnd = "TypingEnd"

    // Typing clip (6.56 s): 0–0.43 s leans in, 0.43–5.80 s types with the head down, 5.80–6.27 s straightens up.
    // While the other person types, the middle part repeats; when the message arrives, the ending plays.
    static let typingLoopStart: Float = 0.43
    static let typingLoopEnd: Float = 5.80
    static let typingDone: Float = 6.27

    static let crossFade: Double = 0.3
}

enum ModelPath {
    static let duck = "models/duck.glb"
    static let keyboard = "models/keyboard.glb"
    static let egg = "models/egg.glb"
}
