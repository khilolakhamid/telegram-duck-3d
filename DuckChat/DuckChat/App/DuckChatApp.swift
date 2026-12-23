import SwiftUI

@main
struct DuckChatApp: App {
    @StateObject private var state = DuckChatState()

    var body: some Scene {
        WindowGroup {
            ChatScreen()
                .environmentObject(state)
                .preferredColorScheme(.light)
        }
    }
}
